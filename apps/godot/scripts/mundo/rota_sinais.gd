class_name RotaSinais
extends Node
## Mantém a estação e seus PTYs vivos. Cada ilha ocupa uma região separada do mundo.
const MISSAO := Campanha.SINAIS
const PCS := ["", "pc-norte", "pc-sul"]
const NOMES := ["rota.base", "rota.norte", "rota.sul"]
const DISTANCIA := 2304
var palco: Teatro
var mundo: Estacao
var local := 0
var inicio: Vector2
var destinos := {}
var monitores := {}
var leitura := []
var clank: Pinguim
var cortina := ColorRect.new()
var audio := PaisagemSonora.new()
var viajando := false


func instalar(teatro: Teatro) -> void:
	palco = teatro
	mundo = palco.mundo
	palco.add_child(self)
	add_child(audio)
	var camada := CanvasLayer.new()
	camada.layer = 40
	add_child(camada)
	cortina.color = Color("#06151d")
	cortina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cortina.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cortina.hide()
	camada.add_child(cortina)
	audio.mudar(0)


func legenda() -> String:
	if local == 0:
		return Roteiro.fala("rota.porta") if mundo.porta_aberta else ""
	var seguinte := (local + 1) % PCS.size()
	return Roteiro.fala(NOMES[local]) + "   ·   " + Roteiro.fala("rota.viajar") % Roteiro.fala(NOMES[seguinte])


func tratar(tecla: InputEvent) -> bool:
	if viajando:
		return true
	if not mundo.roteador.movimento_livre() or not tecla is InputEventKey:
		return false
	if not tecla.is_pressed() or tecla.is_echo() or tecla.keycode != KEY_G:
		return false
	if local == 0 and not mundo.porta_aberta:
		return false
	viajar()
	return true


func viajar() -> void:
	if viajando or not mundo.roteador.movimento_livre():
		return
	viajando = true
	mundo.jogador.controlado = false
	mundo.jogador.entrada = Vector2.ZERO
	cortina.modulate.a = 0.0
	cortina.show()
	var proximo := (local + 1) % PCS.size()
	audio.mudar(proximo)
	await create_tween().tween_property(cortina, "modulate:a", 1.0, 0.26).finished
	_chegar(proximo)
	await create_tween().tween_property(cortina, "modulate:a", 0.0, 0.35).finished
	cortina.hide()
	viajando = false
	mundo.jogador.controlado = mundo.teclado_move_jogador and mundo.roteador.movimento_livre()
	if local == 1:
		palco._agendar("Clank")
	palco._proxima()


func _chegar(indice: int) -> void:
	if local == 0:
		inicio = mundo.jogador.position
	local = indice
	if local != 0 and not destinos.has(local):
		_criar_ilha(local)
	mundo.jogador.position = inicio if local == 0 else destinos[local]
	var esquerda := indice * DISTANCIA
	palco.camera.limit_left = esquerda
	palco.camera.limit_right = esquerda + mundo.mapa.largura * GerenciadorTiles.PECA
	palco.camera.reset_smoothing()
	palco._atualizar_hud()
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
		clank.collision_layer = 0
		palco.elenco.Clank = clank
		palco._legenda(clank, Vector2(-48, -58)).text = "Clank"
		mundo.interativos.append({"nome": "Clank", "ponto": clank.position, "dica": Roteiro.fala("rota.clank")})


func interagir(id: String) -> bool:
	if id == "Clank":
		palco.evento.emit(&"NPCEncountered", id, null)
		palco._iniciar(MISSAO if mundo.progresso.completa(MISSAO) else "Clank")
		return true
	if id not in ["pc-norte", "pc-sul"]:
		return false
	mundo.abrir_terminal(MISSAO, id)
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
