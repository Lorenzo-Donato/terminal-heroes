class_name RotaSinais
extends Node
## Mantém a estação e seus PTYs vivos. Cada ilha ocupa uma região separada do mundo.
const MISSAO := Campanha.SINAIS
const PCS := ["", "pc-norte", "pc-sul"]
const NOMES := ["rota.base", "rota.norte", "rota.sul"]
const DISTANCIA := 2304
var turno := TurnoPolar.new()
var palco: Teatro
var mundo: Estacao
var local := 0
var inicio: Vector2
var destinos := {}
var monitores := {}
var leitura := []
var clank: Pinguim
var cortina := ColorRect.new()
var viajando := false


func instalar(teatro: Teatro) -> void:
	palco = teatro
	mundo = palco.mundo
	palco.add_child(self)
	add_child(turno)
	turno.instalar(mundo)
	turno.hora_mudou.connect(palco._atualizar_hud)
	turno.conforto_mudou.connect(palco._atualizar_hud)
	turno.aquecedor.mudou.connect(_temperatura)
	turno.boletim.mudou.connect(_boletim)
	turno.gerador.mudou.connect(_gerador)
	var camada := CanvasLayer.new()
	camada.layer = 40
	add_child(camada)
	cortina.color = Color("#06151d")
	cortina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cortina.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cortina.hide()
	camada.add_child(cortina)
	_montar_entradas()


func _montar_entradas() -> void:
	var origem := mundo.mapa.inicio
	_placa_entrada("trilha-taberna", origem + Vector2i(-3, 0), "rota.trilha_taberna", "mina.taberna")
	_placa_entrada("entrada-atlas", origem + Vector2i(3, 0), "rota.entrada_atlas", "atlas.nome")
	_placa_entrada("doca-sinais", origem + Vector2i(-5, 0), "rota.doca_sinais", "rota.norte")
	turno.montar_gerador()
	var arquivo := mundo.mapa.sala("arquivo")
	if not arquivo.is_empty():
		for cofre in mundo.mapa.objetos_da("cofre"):
			if arquivo["rect"].has_point(cofre["celula"]):
				mundo.interativos.append({"nome": "cofre-arquivo", "ponto": Estacao.centro(cofre["celula"]),
					"dica": Roteiro.fala("estacao.cofre.dica")})
				break


func _placa_entrada(id: String, celula: Vector2i, chave_dica: String, chave_rotulo: String) -> void:
	if not mundo.mapa.andavel(celula):
		return
	var ponto := Estacao.centro(celula)
	var poste := Polygon2D.new()
	poste.position = ponto
	poste.polygon = PackedVector2Array([Vector2(-6, -2), Vector2(6, -2), Vector2(6, -16), Vector2(-6, -16)])
	poste.color = Color("#4a6678")
	mundo.add_child(poste)
	var placa := palco._legenda(poste, Vector2(-48, -32))
	placa.text = Roteiro.fala(chave_rotulo)
	mundo.interativos.append({"nome": id, "ponto": ponto, "dica": Roteiro.fala(chave_dica)})


func na_mina() -> bool:
	return local == TurnoPolar.MINA


func no_refugio() -> bool:
	return local in [TurnoPolar.TABERNA, TurnoPolar.MINA]


func _temperatura(anterior: int, _atual: int) -> void:
	palco.fila.erase("mina.calor")
	palco.fila.erase("mina.queda")
	if turno.quente():
		palco.evento.emit(&"ServiceRestored", Campanha.VIGIA, null)
		if turno.era_frio(anterior):
			palco.sinalizar_servico(true)
		if local == TurnoPolar.MINA:
			palco._agendar("mina.calor")
	elif turno.frio():
		palco.evento.emit(&"ServiceUnavailable", Campanha.VIGIA, null)
		if turno.era_quente(anterior):
			palco.sinalizar_servico(false)
			if local == TurnoPolar.MINA and palco.memoria.has("mina.calor"):
				palco._agendar("mina.queda")
	palco._atualizar_hud()


func _boletim(anterior: int, _atual: int) -> void:
	if turno.boletim.operacional():
		palco.evento.emit(&"ServiceRestored", Campanha.RONDA, null)
		if turno.era_frio(anterior):
			palco.sinalizar_servico(true)
	elif turno.boletim.inoperante():
		palco.evento.emit(&"ServiceUnavailable", Campanha.RONDA, null)
		if turno.era_quente(anterior):
			palco.sinalizar_servico(false)
	palco._atualizar_hud()


func _gerador(anterior: int, _atual: int) -> void:
	if turno.gerador.operacional():
		palco.evento.emit(&"ServiceRestored", Campanha.PULSO, null)
		if turno.era_frio(anterior):
			palco.sinalizar_servico(true)
	elif turno.gerador.inoperante():
		palco.evento.emit(&"ServiceUnavailable", Campanha.PULSO, null)
		if turno.era_quente(anterior):
			palco.sinalizar_servico(false)
	palco._atualizar_hud()


func legenda() -> String:
	if no_refugio():
		return turno.legenda(local)
	if local == 0:
		if not mundo.porta_aberta:
			return ""
		var texto := Roteiro.fala("rota.porta")
		if turno.gerador.operacional():
			return texto + "   ·   " + Roteiro.fala("pulso.hud.ativo")
		if turno.gerador.inoperante():
			return texto + "   ·   " + Roteiro.fala("pulso.hud.parado")
		return texto
	var seguinte := (local + 1) % PCS.size()
	return Roteiro.fala(NOMES[local]) + "   ·   " + Roteiro.fala("rota.viajar") % Roteiro.fala(NOMES[seguinte])


func tratar(tecla: InputEvent) -> bool:
	if viajando:
		return true
	if not mundo.roteador.movimento_livre() or not tecla is InputEventKey:
		return false
	if not tecla.is_pressed() or tecla.is_echo() or tecla.get_modifiers_mask() != 0:
		return false
	if tecla.keycode == KEY_T and (local == 0 or no_refugio()):
		viajar(turno.seguinte(local))
		return true
	if tecla.keycode != KEY_G or no_refugio():
		return false
	if local == 0 and not mundo.porta_aberta:
		return false
	viajar()
	return true


func viajar(proximo := -1) -> void:
	if viajando or not mundo.roteador.movimento_livre():
		return
	viajando = true
	mundo.jogador.controlado = false
	mundo.jogador.entrada = Vector2.ZERO
	cortina.modulate.a = 0.0
	cortina.show()
	if proximo < 0:
		proximo = (local + 1) % PCS.size()
	await create_tween().tween_property(cortina, "modulate:a", 1.0, 0.26).finished
	_chegar(proximo)
	await create_tween().tween_property(cortina, "modulate:a", 0.0, 0.35).finished
	cortina.hide()
	viajando = false
	mundo.jogador.controlado = mundo.teclado_move_jogador and mundo.roteador.movimento_livre()
	if local == TurnoPolar.MINA:
		palco._agendar("mina.chegada")
		if mundo.progresso.completa(Campanha.VIGIA):
			palco._agendar(Campanha.VIGIA)
		if turno.quente():
			palco._agendar("mina.calor")
		elif turno.frio() and palco.memoria.has("mina.calor"):
			palco._agendar("mina.queda")
	if local == 1:
		palco._agendar("Clank")
	palco._proxima()


func _chegar(indice: int) -> void:
	if local == 0:
		inicio = mundo.jogador.position
	local = indice
	if no_refugio() and not destinos.has(local):
		destinos.merge(turno.montar(palco.elenco, DISTANCIA))
	elif local != 0 and not destinos.has(local):
		_criar_ilha(local)
	mundo.jogador.position = inicio if local == 0 else destinos[local]
	var esquerda := indice * DISTANCIA
	palco.camera.limit_left = esquerda
	palco.camera.limit_right = esquerda + (TurnoPolar.LARGURA if no_refugio() else mundo.mapa.largura * 32)
	palco.camera.limit_bottom = TurnoPolar.ALTURA if no_refugio() else mundo.mapa.altura * 32
	mundo._ao_mudar_contexto(mundo.roteador.atual, mundo.roteador.atual)
	mundo.jogador.controlado = false
	palco.camera.reset_smoothing()
	palco._atualizar_hud()
	if no_refugio():
		palco.evento.emit(&"LocationUnlocked", turno.nome(local), Campanha.VIGIA)
	else:
		palco.evento.emit(&"LocationUnlocked", NOMES[local], MISSAO)


static func gerar(indice: int) -> Mapa:
	var mapa := GeradorMapa.gerar(53 if indice == 1 else 119)
	var piso := "dirty-antartic-industrial" if indice == 1 else "dark-violet"
	for sala in mapa.salas:
		if sala.nome not in ["entrada", "laboratorio"]:
			continue
		var area: Rect2i = sala.rect
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				mapa.definir(Vector2i(x, y), piso, false)
	return mapa


func _criar_ilha(indice: int) -> void:
	var mapa := gerar(indice)
	var base := Vector2(indice * DISTANCIA, 0)
	var terreno := TerrenoEstacao.desenhar(mapa, mundo.tiles)
	terreno.position = base
	mundo.add_child(terreno)
	var pc: String = PCS[indice]
	for info in mapa.objetos:
		if info.categoria == "portao":
			continue
		if info.interacao == "painel":
			continue
		var objeto := Objeto.criar(info)
		objeto.position += base
		mundo.add_child(objeto)
		if info.interacao == "crt":
			var ponto := base + Estacao.centro(info.celula)
			mundo.interativos.append({"nome": pc, "ponto": ponto, "dica": Roteiro.fala("rota.usar") % pc})
			destinos[indice] = ponto + Vector2(-20, 34)
			var nome := palco._legenda(objeto, Vector2(-48, -72))
			monitores[indice] = {"objeto": objeto, "nome": nome}
			_atualizar(indice)
	if indice == 1:
		clank = mundo._criar_pinguim("peng-mechanic", base + Estacao.centro(mapa.npc), 0)
		clank.collision_layer = 1
		palco.elenco.Clank = clank
		palco._legenda(clank, Vector2(-48, -58)).text = "Clank"
		mundo.interativos.append({"nome": "Clank", "ponto": clank.position, "dica": Roteiro.fala("rota.clank")})


func interagir(id: String) -> bool:
	if local == 0 and _interagir_base(id):
		return true
	if no_refugio() and _interagir_refugio(id):
		return true
	if id == "Clank":
		palco.evento.emit(&"NPCEncountered", id, null)
		palco._iniciar(MISSAO if mundo.progresso.completa(MISSAO) else "Clank")
		return true
	if id not in ["pc-norte", "pc-sul"]:
		return false
	mundo.abrir_terminal(MISSAO, id)
	return true


func _interagir_base(id: String) -> bool:
	match id:
		"trilha-taberna":
			viajar(TurnoPolar.TABERNA)
		"entrada-atlas":
			palco.atlas.alternar()
		"doca-sinais":
			if mundo.porta_aberta:
				viajar(1)
			else:
				palco.mostrar_nota(Roteiro.fala("rota.norte"), Roteiro.fala("rota.doca_fechada"))
		"cofre-arquivo":
			palco._iniciar("estacao.cofre")
		"pc-gerador":
			mundo.abrir_terminal(Campanha.PULSO, id)
		_:
			return false
	return true


func _interagir_refugio(id: String) -> bool:
	match id:
		"escada":
			viajar(turno.seguinte(local))
		"aquecedor-mina":
			palco.mostrar_nota(Roteiro.fala("mina.manometro.titulo"), turno.inspecionar_aquecedor())
		"quadro-taberna":
			palco._iniciar("mina.quadro")
		"pc-mina":
			mundo.abrir_terminal(Campanha.VIGIA, id)
		"pc-taberna":
			mundo.abrir_terminal(Campanha.RONDA, id)
		"Bruma", "Sol":
			palco.evento.emit(&"NPCEncountered", id, null)
			palco._iniciar(turno.conversa(id))
		_:
			return false
	return true


## Mostra a configuração e os recibos da última validação, nunca presume um processo vivo.
func observar(valores: Array) -> void:
	leitura = valores.duplicate() if valores.size() == 4 else []
	for indice in monitores:
		_atualizar(indice)


func _atualizar(indice: int) -> void:
	var pc: Dictionary = monitores[indice]
	var estado := "?"
	var cor := Color.LIGHT_GRAY
	var i := indice - 1
	if not leitura.is_empty() and leitura[i] != null:
		if not leitura[i]:
			estado = "!"
			cor = Color.SALMON
		elif leitura[i + 2] == true:
			estado = "RX"
			cor = Color.AQUAMARINE
		else:
			estado = str(24100 + indice)
			cor = Color.GOLD
	pc.objeto.indicar(cor)
	pc.nome.text = "%s · %s" % [PCS[indice], estado]
	pc.nome.modulate = cor
