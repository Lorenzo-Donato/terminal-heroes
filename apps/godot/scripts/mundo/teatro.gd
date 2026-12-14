class_name Teatro
extends Node
## O palco só ocupa o teclado em DIALOGO. Leituras do Linux nunca tomam o foco.
signal evento(tipo: StringName, origem: String, valor: Variant)

var oficina := Oficina.new()
var atlas := EstacaoLinux.new()
var rota := RotaSinais.new()
var mundo: Estacao
var elenco := {}
var fila: Array[String] = []
var cena := ""
var pagina := 0
var escolha := 0
var destino := ""
var pc_destino := "crt"
var tela_cheia := false
var memoria: Dictionary
var camera: Camera2D
var movimento: Tween
var ator: Pinguim
var casa := Vector2.ZERO
var faixa := Label.new()
var farol: Label
var indice_mira: Label
var luz := -1
var lampada := Polygon2D.new()
var _iniciadas := {}
var _ultima := ""
var _sons := SonsEstacao.new()
var _guia: Pinguim
var _trajeto: Array[Vector2i] = []
var _marcador := Label.new()


func instalar(estacao: Estacao) -> void:
	mundo = estacao
	memoria = mundo.progresso.historia
	camera = mundo.jogador.get_node("Camera")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mundo.add_child(self)
	add_child(_sons)
	_montar()
	rota.instalar(self)
	atlas.instalar(mundo, camera, faixa)
	mundo.brain.mudou.connect(_reagir)
	mundo.brain.expirou.connect(_expirar)
	mundo._radio.evento.connect(observar)
	mundo._aurora_brain.mudou.connect(_aurora)
	mundo._radio.observador.equipamento.mudou.connect(_estado_radio)
	mundo._cliente_labd.desconectado.connect(func(_motivo: String) -> void: invalidar())
	mundo.roteador.mudou.connect(_contexto)
	if mundo.missao_atual() == PrimeirosPassos.MISSAO and not memoria.has("Bootstead"):
		fila.append("Bootstead")
	for id in mundo.progresso.completas:
		if id != Campanha.VIGIA and id in Roteiro.CENAS and not memoria.has(id) and mundo.progresso.completa(id):
			fila.append(id)
	_reunir(true)
	_verificar_vigilia()
	_atualizar_hud()
	_proxima.call_deferred()


func _montar() -> void:
	var crt: Dictionary = mundo.mapa.objetos_da("crt").front()
	var ocupadas := [mundo.mapa.npc, mundo.mapa.aurora, mundo.mapa.inicio]
	for x in range(-1, 2):
		for y in range(1, 3):
			ocupadas.append(crt.celula + Vector2i(x, y))
	for objeto in mundo.mapa.objetos:
		if objeto.interacao != "":
			ocupadas.append(objeto.celula)
	for id: String in Roteiro.ELENCO:
		var dados: Array = Roteiro.ELENCO[id]
		var sala := mundo.mapa.sala(dados[1])
		if sala.is_empty():
			sala = mundo.mapa.sala("entrada")
		var local := _lugar(sala.rect, ocupadas)
		if local == Vector2i.ZERO:
			continue
		ocupadas.append(local)
		var p := mundo._criar_pinguim("peng-" + dados[0], Estacao.centro(local), 0)
		p.collision_layer = 1
		p.collision_mask = 0 # o jogador vê os pés sólidos, a rota não o empurra
		elenco[id] = p
		var nome := _legenda(p, Vector2(-48, -58))
		nome.text = id
		if id != "Sudo" or mundo.porta_aberta:
			_habilitar(id)
	if mundo.aurora != null:
		elenco["Aurora"] = mundo.aurora
	mundo.add_child(oficina)
	oficina.chamada_alterada.connect(_chamado)
	oficina.instalar(elenco.Kernel, crt.celula, mundo.mapa, ocupadas)
	if elenco.has("Mira"):
		indice_mira = _legenda(elenco.Mira, Vector2(-48, -76))
		_atualizar_indice()
	farol = _legenda(mundo, Estacao.centro(crt.celula) + Vector2(-48, -55))
	lampada.polygon = PackedVector2Array([Vector2(-5, 0), Vector2(-3, -4), Vector2(3, -4), Vector2(5, 0), Vector2(3, 4), Vector2(-3, 4)])
	lampada.position = Vector2(48, 18)
	farol.add_child(lampada)
	_indicar(-1)
	mundo._dica.get_parent().add_child(faixa)
	faixa.add_theme_font_size_override("font_size", 10)
	faixa.add_theme_color_override("font_color", Color("#f5da92"))
	faixa.add_theme_color_override("font_outline_color", Color("#091b24"))
	faixa.add_theme_constant_override("outline_size", 4)
	faixa.position = Vector2(9, 5)
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color("#081a29e0")
	fundo.set_content_margin_all(4)
	fundo.set_corner_radius_all(4)
	faixa.add_theme_stylebox_override("normal", fundo)
	mundo.add_child(_marcador)
	_marcador.add_theme_font_size_override("font_size", 11)
	_marcador.add_theme_color_override("font_color", Color("#f5da92"))
	_marcador.add_theme_color_override("font_outline_color", Color("#091b24"))
	_marcador.add_theme_constant_override("outline_size", 3)
	_marcador.z_index = 4
	_marcador.text = "▼"
	mundo._dica.add_theme_color_override("font_outline_color", Color("#091b24"))
	mundo._dica.add_theme_constant_override("outline_size", 4)


func _habilitar(id: String) -> void:
	if not elenco.has(id):
		return
	for alvo in mundo.interativos:
		if alvo.nome == id:
			return
	mundo.interativos.append({"nome": id, "ator": elenco[id], "ponto": elenco[id].position, "dica": "E · " + id})


func _legenda(pai: Node, ponto: Vector2) -> Label:
	var label := Label.new()
	label.position = ponto
	label.size = Vector2(96, 14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_outline_color", Color("#071622"))
	label.add_theme_constant_override("outline_size", 3)
	label.z_index = 3
	pai.add_child(label)
	return label


func _lugar(sala: Rect2i, ocupadas: Array) -> Vector2i:
	var melhor := Vector2i.ZERO
	var distancia := 0.0
	for y in range(sala.position.y + 2, sala.end.y - 1):
		for x in range(sala.position.x + 1, sala.end.x - 1):
			var ponto := Vector2i(x, y)
			if ponto in ocupadas or not mundo.mapa.andavel(ponto):
				continue
			var livre := INF
			for outro: Vector2i in ocupadas:
				livre = minf(livre, ponto.distance_to(outro))
			if livre > distancia:
				melhor = ponto
				distancia = livre
	return melhor


func _contexto(_antes: int, atual: int) -> void:
	faixa.visible = atual == RoteadorEntrada.Contexto.EXPLORACAO
	if faixa.visible:
		_atualizar_hud()
		_proxima.call_deferred()
	elif atual == RoteadorEntrada.Contexto.DIALOGO and not cena.is_empty():
		_focar()


func _atualizar_hud() -> void:
	var alvo := str(memoria.get("Vera", "Vera"))
	if memoria.has("rota." + alvo):
		alvo = "Nix"
	if memoria.has("carta"):
		alvo = "Iris"
	if elenco.has(alvo):
		_marcador.position = elenco[alvo].position + Vector2(-5, -75)
	_marcador.visible = elenco.has(alvo) and not memoria.has("vigilia")
	faixa.text = Roteiro.rota(memoria)
	if memoria.has("carta"):
		faixa.text = Roteiro.fala("mapa_entregue")
	if memoria.has("vigilia"):
		faixa.text = Roteiro.fala("chave") % memoria.vigilia
	if Campanha.concluidas(mundo.progresso) < Campanha.MISSOES.size():
		var id := mundo.missao_atual()
		var titulo := _titulo_crt(id)
		faixa.text = "CRT · " + titulo + "\n" + faixa.text
	if rota.local != 0:
		faixa.text = rota.legenda()
	elif mundo.porta_aberta:
		faixa.text += "\n" + rota.legenda()
	if rota.local == 0:
		faixa.text += "\nL · " + Roteiro.fala("atlas.nome") + "    T · " + Roteiro.fala("mina.taberna")
	faixa.text = rota.turno.calendario() + "\n" + faixa.text
	faixa.reset_size()
	faixa.visible = mundo.roteador.movimento_livre() and not atlas.ativa
	farol.visible = mundo.progresso.tutorial_ativo or luz >= 0


func _titulo_crt(id: String) -> String:
	var titulo := TraducoesMissao.titulo(id, Campanha.TITULOS.get(id, id))
	var lidas: Array = mundo.brain.objetivos(id)
	if id != Campanha.IDENTIDADE or lidas.is_empty():
		return titulo
	return titulo + " · " + (Roteiro.fala("credencial.incerta") if lidas.has(null) else "%d/3" % lidas.count(true))


func credencial(missao: String) -> String:
	if missao == Campanha.MANUAL and mundo.progresso.completa(Campanha.IDENTIDADE):
		return Roteiro.fala("credencial.arquivo")
	if missao != Campanha.IDENTIDADE:
		return ""
	var lidas: Array = mundo.brain.objetivos(missao)
	if lidas.is_empty() or lidas[0] == null:
		return Roteiro.fala("credencial.sem-leitura")
	if lidas[0]:
		return Roteiro.fala("credencial.codigo-ok")
	return Roteiro.fala("credencial.pendente")


## Quem aceitou a carta acompanha a entrega. A posição de interação segue o ator.
func _reunir(carregando: bool) -> void:
	var nome := str(memoria.get("Vera", ""))
	if not memoria.has("rota." + nome) or not elenco.has(nome) or not elenco.has("Nix"):
		return
	_guia = elenco[nome]
	var origem := mundo.celula_de(_guia.position)
	var destino_nix := mundo.celula_de(elenco.Nix.position)
	_trajeto = mundo.mapa.caminho_ate_bancada(origem, destino_nix)
	if carregando and not _trajeto.is_empty():
		_guia.position = Estacao.centro(_trajeto.back())
		_trajeto.clear()
		_guia.direcao = Pinguins.direcao_de(elenco.Nix.position - _guia.position)


func _chamado(ativa: bool) -> void:
	if ativa:
		_agendar("kernel.lume")
	else:
		fila.erase("kernel.lume")


func _physics_process(delta: float) -> void:
	if ator != oficina.mestre:
		var livre := mundo.roteador.movimento_livre() and not rota.viajando and rota.local == 0
		oficina.andar(delta, livre, mundo.jogador.position)
	if _trajeto.is_empty() or ator == _guia:
		return
	if not mundo.roteador.movimento_livre():
		_guia.entrada = Vector2.ZERO
		return
	var ponto := Estacao.centro(_trajeto.front())
	var passo := ponto - _guia.position
	if passo.length() > 1.0:
		_guia.entrada = passo.limit_length(_guia.velocidade * delta) / (_guia.velocidade * delta)
		return
	_guia.entrada = Vector2.ZERO
	_trajeto.pop_front()
	if _trajeto.is_empty():
		_guia.direcao = Pinguins.direcao_de(elenco.Nix.position - _guia.position)


func _estado_radio(_anterior: int, atual: int) -> void:
	if atual != EstadoEquipamento.Estado.OPERACIONAL:
		fila.erase("retorno")
	if atual not in [EstadoEquipamento.Estado.INOPERANTE, EstadoEquipamento.Estado.DEGRADADO]:
		fila.erase("queda")


func interagir(id: String) -> bool:
	if rota.interagir(id):
		return true
	if id not in Roteiro.ELENCO:
		return false
	evento.emit(&"NPCEncountered", id, null)
	if id == "Kernel" and oficina.chamada and not memoria.has("kernel.lume"):
		fila.erase("kernel.lume")
		_iniciar("kernel.lume")
	else:
		var ativo := mundo._radio.observador.equipamento.estado == EstadoEquipamento.Estado.OPERACIONAL
		_iniciar(Roteiro.encontro(id, memoria, ativo))
	return true


func iniciou(id: String, pc: String) -> void:
	if not _iniciadas.has(pc) or _iniciadas[pc] != id:
		_iniciadas[pc] = id
		evento.emit(&"MissionStarted", id, pc)
	_atualizar_hud()


func _expirar(id: String) -> void:
	if id == Campanha.VIGIA:
		rota.turno.observar({})
	elif id == Campanha.RONDA:
		rota.turno.observar_ronda({})
	elif id == Campanha.PULSO:
		rota.turno.observar_gerador({})
	elif id == PrimeirosPassos.MISSAO:
		_indicar(-1)
	elif id == Campanha.MANUAL:
		_atualizar_indice()
	elif id == Campanha.IDENTIDADE:
		_atualizar_hud()
	elif id == Campanha.LINUX:
		atlas.observar([])
	elif id == RotaSinais.MISSAO:
		rota.observar([])


func concluiu(id: String) -> void:
	evento.emit(&"MissionCompleted", id, null)
	if id == Campanha.VIGIA and not rota.na_mina():
		return
	if id == Campanha.RONDA and not rota.no_refugio():
		return
	if id == Campanha.MANUAL:
		_atualizar_indice()
	if id == Campanha.REVISAO:
		fila.erase("amostra")
	if id == Campanha.PORTA:
		_habilitar("Sudo")
		evento.emit(&"LocationUnlocked", "servidor", id)
	_agendar(id)


func _verificar_vigilia() -> void:
	if memoria.has("carta") and mundo.progresso.completa(Campanha.REVISAO):
		_agendar("vigilia")


func _agendar(id: String, repetir := false) -> void:
	if id in Roteiro.CENAS and (repetir or not memoria.has(id)) and id != cena and not fila.has(id):
		fila.append(id)
		_proxima.call_deferred()


func _aurora() -> void:
	var estado := mundo._aurora_brain.estado
	if estado == AuroraBrain.Estado.ENTREGA and not mundo.progresso.completa(Campanha.REVISAO):
		_agendar("amostra")
	elif estado != AuroraBrain.Estado.ENTREGA:
		fila.erase("amostra")


func observar(e: EventosMissao.Evento) -> void:
	match e.gatilho:
		EventosMissao.Gatilho.OBJETIVO_CONCLUIDO:
			evento.emit(&"TerminalChallengeSolved", e.missao, e.objetivo)
		EventosMissao.Gatilho.RADIO_RESTAURADO:
			evento.emit(&"ServiceRestored", "radio", null)
			fila.erase("queda")
			_agendar("retorno")
		EventosMissao.Gatilho.RADIO_INDISPONIVEL, EventosMissao.Gatilho.RADIO_DEGRADADO:
			evento.emit(&"ServiceUnavailable", "radio", null)
			fila.erase("retorno")
			if memoria.has("retorno"):
				_agendar("queda")


func _reagir(id: String, valores: Array, sondas: Dictionary) -> void:
	if id == Campanha.VIGIA:
		rota.turno.observar(sondas)
	if id == Campanha.RONDA:
		rota.turno.observar_ronda(sondas)
	if id == Campanha.PULSO:
		rota.turno.observar_gerador(sondas)
	if id == PrimeirosPassos.MISSAO:
		oficina.responder(sondas.get("turno") == true)
	evento.emit(&"LaboratoryStateChanged", id, valores)
	if id == Campanha.IDENTIDADE:
		_atualizar_hud()
	if id == Campanha.MANUAL:
		_atualizar_indice()
	if id == Campanha.LINUX:
		atlas.observar(valores)
	if id == RotaSinais.MISSAO:
		rota.observar(valores)
	if id == PrimeirosPassos.MISSAO and valores.size() == 5:
		_indicar(-1 if valores[4] == null else int(valores[4]))


func encerrar(t: TerminalVivo) -> void:
	_iniciadas.erase(t.identidade)


func invalidar(id := "") -> void:
	mundo.brain.esquecer(id)
	if id.is_empty() or id == Campanha.VIGIA:
		rota.turno.observar({})
	if id.is_empty() or id == Campanha.RONDA:
		rota.turno.observar_ronda({})
	if id.is_empty() or id == Campanha.PULSO:
		rota.turno.observar_gerador({})
	if id.is_empty() or id == Campanha.LINUX:
		atlas.observar([])
	if id.is_empty() or id == RotaSinais.MISSAO:
		rota.observar([])
	if id == Campanha.PORTA:
		mundo.interativos = mundo.interativos.filter(func(alvo: Dictionary) -> bool: return alvo.nome != "Sudo")
	if id == Campanha.REVISAO:
		fila.erase("vigilia")
		fila.erase("amostra")
	if id == Campanha.RADIO:
		fila.erase("retorno")
		fila.erase("queda")
	if id.is_empty():
		fila.erase("amostra")
		_iniciadas.clear()
		fila.erase("retorno")
		fila.erase("queda")
	else:
		fila.erase(id)
	if id.is_empty() or id == Campanha.IDENTIDADE:
		_atualizar_hud()
	if id.is_empty() or id == Campanha.MANUAL:
		_atualizar_indice()
	if id.is_empty() or id == PrimeirosPassos.MISSAO:
		_indicar(-1)


func _indice_conferido() -> bool:
	var lidas: Array = mundo.brain.objetivos(Campanha.MANUAL)
	return lidas.size() == 3 and lidas[0] == true and lidas[2] == true


func _atualizar_indice() -> void:
	if indice_mira == null:
		return
	var arquivado := mundo.progresso.completa(Campanha.MANUAL)
	indice_mira.visible = arquivado or _indice_conferido()
	indice_mira.text = Roteiro.fala("indice.arquivado" if arquivado else "indice.conferido")
	indice_mira.modulate = Color("#ffda91") if arquivado else Color.AQUAMARINE


func _indicar(valor: int) -> void:
	luz = valor
	oficina.iluminar(valor)
	if valor < 0 and mundo.brain.objetivos(PrimeirosPassos.MISSAO).is_empty():
		oficina.responder(false)
	farol.text = [Roteiro.fala("farol_incerto"), Roteiro.fala("farol_apagado"), Roteiro.fala("farol_ativo")][valor + 1]
	farol.modulate = [Color.LIGHT_GRAY, Color.SALMON, Color.AQUAMARINE][valor + 1]
	farol.visible = mundo.progresso.tutorial_ativo or valor >= 0
	if valor == 1:
		_agendar("sinal")
	else:
		fila.erase("sinal")


## Ao avançar pelo painel, a cena termina antes de abrir o próximo PTY.
func transicao(proxima: String) -> bool:
	if fila.is_empty() or proxima.is_empty() or mundo.terminal.abertura_pendente():
		return false
	tela_cheia = mundo.roteador.atual == RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA
	destino = proxima
	mundo.sair_do_terminal()
	_proxima()
	return true


func _proxima() -> void:
	if atlas.ativa or rota.viajando or not mundo.roteador.movimento_livre() or not cena.is_empty():
		return
	if not fila.is_empty():
		_iniciar(fila.pop_front())
	elif not destino.is_empty():
		var id := destino
		destino = ""
		mundo.abrir_terminal(id, pc_destino)
		pc_destino = "crt"
		if tela_cheia and mundo.roteador.no_terminal():
			mundo.roteador.ir(RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA)
		tela_cheia = false


func sinalizar_servico(operacional: bool) -> void:
	_sons.tocar(SonsEstacao.Efeito.OPERACIONAL if operacional else SonsEstacao.Efeito.FALHA)


func mostrar_nota(titulo: String, texto: String) -> void:
	mundo._caixa.apresentar(titulo, texto)
	mundo.roteador.ir(RoteadorEntrada.Contexto.DIALOGO)


func _iniciar(id: String) -> void:
	cena = id
	pagina = 0
	escolha = 0
	evento.emit(&"CutsceneStarted", cena, null)
	if cena in ["queda", "before-the-storm", "mina.queda"]:
		_sons.tocar(SonsEstacao.Efeito.FALHA)
	elif cena not in ["Bootstead", Campanha.PORTA]:
		_sons.tocar(SonsEstacao.Efeito.RECUPERACAO)
	mundo.roteador.ir(RoteadorEntrada.Contexto.DIALOGO)
	_mostrar()


func _opcoes() -> Array:
	if cena == "mina.chegada" and pagina == 1:
		return [Roteiro.fala("abrir"), Roteiro.fala("explorar")]
	if cena == "Vera" and not memoria.has(cena):
		return Roteiro.ESCOLHAS[cena]
	if cena == "TUX-01":
		return [Roteiro.fala("computador"), "Linux", Roteiro.fala("servidor")]
	if cena == "vigilia" or (cena == "escuta" and pagina == 1):
		return Roteiro.ESCOLHAS[cena]
	if cena == "silent-radio" and pagina == 2:
		return [Roteiro.fala("ouvir"), Roteiro.fala("apoiar")]
	if cena == "Iris":
		return [Roteiro.fala("editar"), Roteiro.fala("revisar"), Roteiro.fala("sair")]
	if cena == "kernel.disco" and pagina == 1:
		return [Roteiro.fala("explorar"), Roteiro.fala("abrir")]
	if cena == "Kernel":
		return [Roteiro.fala("kernel.ler"), Roteiro.fala("kernel.ficar")]
	if cena == "Orin" or (cena == "Bootstead" and pagina == Roteiro.CENAS[cena].size() - 1):
		return [Roteiro.fala("abrir"), Roteiro.fala("explorar")]
	return []


func tratar(tecla: InputEvent) -> bool:
	if not rota.viajando and rota.local == 0 and atlas.tratar(tecla):
		if not atlas.ativa:
			_atualizar_hud()
			_proxima.call_deferred()
		return true
	if not atlas.ativa and rota.tratar(tecla):
		return true
	if not mundo._caixa.visible or not tecla.is_pressed() or tecla.is_echo():
		return false
	if mundo._caixa.lendo_dica:
		return false
	if tecla.is_action("ui_left"):
		return escolher(-1)
	if tecla.is_action("ui_right"):
		return escolher(1)
	return false


func escolher(delta: int) -> bool:
	if cena.is_empty() or _opcoes().is_empty():
		return false
	escolha = posmod(escolha + delta, _opcoes().size())
	mundo._caixa.opcoes(_opcoes(), escolha)
	return true


func _mostrar() -> void:
	var linha: Array = Roteiro.CENAS[cena][pagina]
	_ultima = linha[0]
	var texto := Roteiro.fala(linha[1])
	var fala_mina := rota.turno.fala_atual(cena)
	if not fala_mina.is_empty():
		texto = fala_mina
	if cena == "Kernel" and mundo.progresso.completa(Campanha.VIGIA):
		texto = Roteiro.fala("mina.kernel")
	if cena == "Mira" and _indice_conferido() and not mundo.progresso.completa(Campanha.MANUAL):
		texto = Roteiro.fala("indice.mira")
	if cena == "escuta" and pagina == 0 and memoria.has("kernel.lume"):
		texto = Roteiro.fala("escuta.lume")
	if cena == "Iris":
		texto += "\n" + Roteiro.fala("conectar")
		if memoria.has("carta"):
			texto += Roteiro.fala("mapa_antenas")
	if cena == "Kernel" and memoria.has("kernel.cha"):
		texto = Roteiro.fala("kernel.volta")
	if cena == "Vera" and memoria.has(cena):
		texto = Roteiro.rota(memoria)
	if cena.begins_with("rota.") and memoria.has("carta"):
		texto = Roteiro.fala("ronda")
	if cena == Campanha.PORTA and pagina == 0 and memoria.get("silent-radio") == "Mira":
		texto = Roteiro.fala("pedido_mira")
	if cena == Campanha.PORTA and pagina == 2 and memoria.has("carta"):
		texto += Roteiro.fala("capa")
	var vinculo := memoria.values().count(_ultima)
	var titulo := "%s   ·   %d/%d" % [_ultima, pagina + 1, Roteiro.CENAS[cena].size()]
	if vinculo > 0:
		titulo += "   ♥ %d" % vinculo
	var conversa := cena == _ultima or cena.begins_with("rota.") or (cena.begins_with("mina.") and _ultima in ["Sol", "Bruma"])
	mundo._caixa.apresentar(titulo, texto, _ultima if conversa else "")
	mundo._caixa.retrato(elenco.get(_ultima))
	mundo._caixa.opcoes(_opcoes(), escolha)
	_focar()


func _focar() -> void:
	var anterior := camera.offset
	_repor()
	if not elenco.has(_ultima) or absf(elenco[_ultima].position.x - mundo.jogador.position.x) > RotaSinais.DISTANCIA * 0.6:
		movimento = create_tween()
		movimento.tween_property(camera, "offset", Vector2.ZERO, 0.25).from(anterior)
		return
	camera.offset = anterior
	ator = elenco[_ultima]
	casa = ator.position
	var vetor := mundo.jogador.position - casa
	if not vetor.is_zero_approx():
		ator.direcao = Pinguins.direcao_de(vetor)
	movimento = create_tween().set_parallel()
	movimento.tween_property(camera, "offset", -vetor + Vector2(0, 44), 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	mundo._caixa.modulate.a = 0.55
	movimento.tween_property(mundo._caixa, "modulate:a", 1.0, 0.2)
	if ator != mundo.aurora:
		ator.entrada = Vector2.ZERO
		var gesto := Label.new()
		gesto.text = "?" if cena in ["Vera", "TUX-01", "Bootstead"] else "!"
		gesto.position = Vector2(18, -51)
		gesto.name = "Expressao"
		ator.add_child(gesto)
		movimento.tween_property(gesto, "position:y", -62.0, 0.3)


func _parar() -> void:
	if ator != null and ator != mundo.aurora:
		ator.entrada = Vector2.ZERO


func _repor() -> void:
	if movimento != null:
		movimento.kill()
	_parar()
	if ator != null and ator != mundo.aurora:
		ator.position = casa
		var gesto := ator.get_node_or_null("Expressao")
		if gesto != null:
			ator.remove_child(gesto)
			gesto.queue_free()
	ator = null
	camera.offset = Vector2.ZERO
	mundo._caixa.modulate.a = 1.0


func avancar(cancelar := false) -> void:
	if cena.is_empty():
		return
	if not cancelar and pagina + 1 < Roteiro.CENAS[cena].size():
		pagina += 1
		_mostrar()
		return
	var final := cena
	var opcoes := _opcoes()
	if not cancelar and cena == "mina.cha":
		if not _servir_cha():
			mundo._caixa.apresentar(_ultima, Roteiro.fala("erro_save"))
			return
	elif not cancelar and not memoria.has(cena):
		var amigo := str(opcoes[escolha]) if cena in Roteiro.ESCOLHAS else _ultima
		if cena == "carta":
			amigo = "Nix"
		if cena == "silent-radio":
			amigo = ["Sudo", "Mira"][escolha]
		if not _registrar(amigo):
			mundo._caixa.apresentar(_ultima, Roteiro.fala("erro_save"))
			mundo._caixa.opcoes(opcoes, escolha)
			return
	if not cancelar:
		_aplicar_escolha()
	_repor()
	cena = ""
	_ultima = ""
	if mundo.terminal != null:
		mundo._desenhar_painel()
	mundo.roteador.ir(RoteadorEntrada.Contexto.EXPLORACAO)
	evento.emit(&"DialogueFinished", final, cancelar)
	evento.emit(&"CutsceneFinished", final, cancelar)
	_atualizar_hud()
	_proxima()


func _servir_cha() -> bool:
	if not mundo.progresso.compartilhar_cha():
		return false
	evento.emit(&"RelationshipChanged", "Bruma/Sol", mundo.progresso.amizade_mina)
	evento.emit(&"RewardGranted", "Bruma", "cha")
	mundo._comemorar.avisar(Roteiro.fala("mina.presente"))
	return true


func _aplicar_escolha() -> void:
	if cena == "mina.chegada" and escolha == 0:
		destino = Campanha.VIGIA
		pc_destino = "pc-mina"
	if cena == "Kernel":
		var visita := "kernel.disco" if escolha == 0 else "kernel.cha"
		evento.emit(&"NarrativeDecisionMade", cena, visita)
		_agendar(visita, true)
	if cena == "kernel.disco" and escolha == 1:
		destino = PrimeirosPassos.MISSAO
	if cena == "TUX-01":
		_agendar(["aula.cpu", "aula.linux", "aula.servidor"][escolha], true)
	if cena == "Iris" and escolha < 2:
		destino = Campanha.REVISAO
		pc_destino = Estacao.BANCADAS_REVISAO[escolha]
	if cena in ["Orin", "Bootstead"] and escolha == 0:
		destino = mundo.missao_atual()


func _registrar(amigo: String) -> bool:
	memoria[cena] = amigo
	if not mundo.progresso.salvar():
		memoria.erase(cena)
		return false
	if cena in Roteiro.ESCOLHAS or cena == "silent-radio":
		evento.emit(&"NarrativeDecisionMade", cena, amigo)
	if cena.begins_with("rota."):
		_reunir(false)
	if cena == "silent-radio":
		_agendar("registro." + amigo)
	if cena == "vigilia":
		_agendar("chave." + amigo)
	if cena == "escuta":
		_agendar("escuta." + amigo)
	if cena in ["carta", Campanha.REVISAO]:
		_verificar_vigilia()
	if cena == "kernel.lume":
		evento.emit(&"HistoricalArtifactDiscovered", "kernel.log", amigo)
	if cena == "carta":
		evento.emit(&"HistoricalArtifactDiscovered", "mapa", amigo)
		_sons.tocar(SonsEstacao.Efeito.OPERACIONAL)
		mundo._comemorar.avisar(Roteiro.fala("recebido"))
	evento.emit(&"RelationshipChanged", amigo, memoria.values().count(amigo))
	evento.emit(&"RewardGranted", cena, "mapa" if cena == "carta" else "vinculo")
	return true
