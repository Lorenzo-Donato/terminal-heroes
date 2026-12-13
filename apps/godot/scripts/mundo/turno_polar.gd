class_name TurnoPolar
extends Node
## O calendário avança só em exploração. A vida útil do processo segue o relógio do Linux.
signal hora_mudou
const TABERNA := 4
const MINA := 5
const LARGURA := InteriorPolar.TAMANHO.x
const ALTURA := InteriorPolar.TAMANHO.y
const PORTA := Vector2(352, 360)
var aquecedor := EstadoEquipamento.new(&"mina")
var mundo: Estacao
var relogio := 0.0
var ceu := CanvasModulate.new()
var mina: InteriorPolar
var crt: Objeto
var bases := {}
var dupla := {}
var terminal: TerminalVivo
var restante := 0.0
var sem_leitura := 0.0
var encontro := 0.0


func instalar(estacao: Estacao) -> void:
	mundo = estacao
	mundo.add_child(ceu)
	aquecedor.mudou.connect(_iluminar)
	_luz()


func calendario() -> String:
	var minutos := mundo.progresso.minutos
	var dia := minutos / 1440
	return Roteiro.fala("mina.data") % [1 + dia / 28, 1 + dia % 28, minutos / 60 % 24, minutos % 60]


func nome(local: int) -> String:
	return {0: "rota.base", TABERNA: "mina.taberna", MINA: "mina.nome"}[local]


func seguinte(local: int) -> int:
	return {0: TABERNA, TABERNA: MINA, MINA: 0}[local]


func legenda(local: int) -> String:
	var rota := Roteiro.fala(nome(local)) + "   ·   T → " + Roteiro.fala(nome(seguinte(local)))
	if local == MINA:
		var estado := "mina.incerto"
		if quente():
			estado = "mina.aceso"
		elif frio():
			estado = "mina.apagado"
		return rota + "\n" + Roteiro.fala(estado)
	return rota + "\nBruma + Sol  ♥ %d   ·   " % mundo.progresso.amizade_mina + Roteiro.fala("mina.horario")


func montar(elenco: Dictionary, distancia: int) -> Dictionary:
	for local in [TABERNA, MINA]:
		var sala := InteriorPolar.new()
		sala.position = Vector2(local * distancia, 0)
		bases[local] = sala.position
		mundo.interativos.append({"nome": "escada", "ponto": sala.position + PORTA,
			"dica": "E → " + Roteiro.fala(nome(seguinte(local)))})
		mundo.add_child(sala)
		sala.montar(local == MINA)
		if local == MINA:
			mina = sala
	var info: Dictionary = mundo.mapa.objetos_da("crt").front().duplicate()
	info.celula = Vector2i(10, 4)
	crt = Objeto.criar(info)
	crt.position += mina.position
	mundo.add_child(crt)
	mundo.interativos.append({"nome": "pc-mina", "ponto": crt.position, "dica": Roteiro.fala("mina.usar")})
	_iluminar(0, aquecedor.estado)
	for id in ["Sol", "Bruma"]:
		var local := _destino(id)
		var p := mundo._criar_pinguim("peng-001" if id == "Sol" else "peng-002", _posto(id, local), 0)
		p.collision_mask = 0
		dupla[id] = {"ator": p, "local": local}
		elenco[id] = p
		var nome_ator := Label.new()
		nome_ator.text = id
		nome_ator.position = Vector2(-14, -59)
		nome_ator.add_theme_font_size_override("font_size", 10)
		nome_ator.add_theme_constant_override("outline_size", 3)
		p.add_child(nome_ator)
		dupla[id].nome = nome_ator
		mundo.interativos.append({"nome": id, "ator": p, "dica": "E · " + id})
	return {TABERNA: bases[TABERNA] + Vector2(350, 255), MINA: crt.position + Vector2(0, 30)}


func conversa(id: String) -> String:
	if dupla.Sol.local == dupla.Bruma.local and mundo.progresso.ultimo_cha != mundo.progresso.minutos / 1440:
		return "mina.cha"
	if id == "Bruma":
		return "mina.volta"
	return "mina.calor" if quente() else "mina.fria"


func _destino(id: String) -> int:
	var hora := mundo.progresso.minutos / 60 % 24
	if hora < 7 or hora >= 18:
		return TABERNA
	return MINA if id == "Sol" or quente() else TABERNA


func _posto(id: String, local: int) -> Vector2:
	var x := 406 if id == "Sol" else 274
	if local == MINA and frio():
		x += 66
	return bases[local] + Vector2(x, 190)


func _andar(id: String, delta: float, livre: bool) -> void:
	var dados: Dictionary = dupla[id]
	var p: Pinguim = dados.ator
	p.entrada = Vector2.ZERO
	if not livre or p.position.distance_to(mundo.jogador.position) < 24:
		return
	var local := _destino(id)
	var alvo := _posto(id, local)
	if local != dados.local:
		var porta := PORTA + Vector2(22 if id == "Sol" else -22, 0)
		alvo = bases[dados.local] + porta
		if p.position.distance_to(alvo) < 2:
			var entrada: Vector2 = bases[local] + porta
			if entrada.distance_to(mundo.jogador.position) > 24:
				dados.local = local
				p.position = entrada
			return
	var passo := alvo - p.position
	if passo.length() > 1:
		p.entrada = passo.limit_length(delta * 48) / (delta * p.velocidade)
	else:
		p.direcao = Pinguins.direcao_de(Vector2.LEFT if id == "Sol" else Vector2.RIGHT)


## Um breve diálogo ambiente quando os dois terminam de chegar, sem capturar o teclado.
func _conversar(delta: float, livre: bool) -> void:
	if dupla.is_empty():
		return
	var juntos: bool = dupla.Sol.local == dupla.Bruma.local
	for pessoa in dupla.values():
		if not pessoa.ator.entrada.is_zero_approx():
			juntos = false
	encontro = encontro + delta if juntos and livre else 0.0
	for id in dupla:
		var inicio := 1 if id == "Bruma" else 5
		var nome_ator: Label = dupla[id].nome
		var fala := encontro >= inicio and encontro < inicio + 4
		var frase := Roteiro.fala("mina." + id) if fala else str(id)
		if nome_ator.text != frase:
			nome_ator.text = frase
			nome_ator.reset_size()
			nome_ator.position.x = -nome_ator.size.x * 0.5


func _physics_process(delta: float) -> void:
	var livre := mundo.roteador.movimento_livre() and not mundo.teatro.rota.viajando
	for id in dupla:
		_andar(id, delta, livre)
	_conversar(delta, livre)
	if livre:
		relogio += delta
		if relogio >= 5.0:
			relogio -= 5.0
			avancar()
	_monitorar(delta)


func avancar() -> void:
	mundo.progresso.minutos += 10
	_luz()
	hora_mudou.emit()
	if mundo.progresso.minutos % 60 == 0 and not mundo.progresso.salvar():
		mundo._comemorar.avisar(Roteiro.fala("erro_save"))


func _luz() -> void:
	var hora := fmod(mundo.progresso.minutos / 60.0, 24.0)
	var sol := smoothstep(5.0, 8.0, hora) - smoothstep(17.0, 20.0, hora)
	ceu.color = Color("#838ec2").lerp(Color.WHITE, sol)


func acompanhar(t: TerminalVivo) -> void:
	terminal = t
	if not t.falha.is_connected(desligar):
		t.falha.connect(desligar)
	restante = 4.0
	sem_leitura = 0.0


func desligar(_motivo := "") -> void:
	terminal = null
	observar({})


func _monitorar(delta: float) -> void:
	if not is_instance_valid(terminal) or terminal.sessao <= 0:
		return
	restante -= delta
	sem_leitura += delta
	if sem_leitura > 12.0:
		aquecedor.definir(EstadoEquipamento.Estado.DESCONHECIDO)
	if restante <= 0:
		restante = 4.0
		terminal.validar()


func observar(sondas: Variant) -> void:
	sem_leitura = 0.0
	restante = 4.0
	if not sondas is Dictionary or not sondas.get("aceso") is bool:
		aquecedor.definir(EstadoEquipamento.Estado.DESCONHECIDO)
	elif sondas.aceso:
		aquecedor.definir(EstadoEquipamento.Estado.OPERACIONAL)
	else:
		aquecedor.definir(EstadoEquipamento.Estado.INOPERANTE)


func quente() -> bool:
	return aquecedor.estado == EstadoEquipamento.Estado.OPERACIONAL


func frio() -> bool:
	return aquecedor.estado == EstadoEquipamento.Estado.INOPERANTE


func _iluminar(_antes: int, _agora: int) -> void:
	if mina == null:
		return
	mina.calor = quente()
	mina.queue_redraw()
	crt.indicar(Color.GOLD if quente() else (Color.SALMON if frio() else Color.LIGHT_GRAY))
