class_name TurnoPolar
extends Node
## O calendário avança só em exploração. A vida útil do processo segue o relógio do Linux.
signal hora_mudou
signal conforto_mudou
const TABERNA := 4
const MINA := 5
const LARGURA := InteriorPolar.TAMANHO.x
const ALTURA := InteriorPolar.TAMANHO.y
const PORTA := Vector2(352, 360)
var aquecedor := EstadoEquipamento.new(&"mina")
var boletim := EstadoEquipamento.new(&"taberna")
var gerador := EstadoEquipamento.new(&"gerador")
var mundo: Estacao
var relogio := 0.0
var ceu := CanvasModulate.new()
var mina: InteriorPolar
var taberna: InteriorPolar
var crt: Objeto
var crt_taberna: Objeto
var crt_gerador: Objeto
var bases := {}
var dupla := {}
var encontro := 0.0
var desconforto := 0.0


func instalar(estacao: Estacao) -> void:
	mundo = estacao
	mundo.add_child(ceu)
	aquecedor.mudou.connect(_iluminar)
	boletim.mudou.connect(_iluminar_taberna)
	gerador.mudou.connect(_iluminar_gerador)
	_luz()


func calendario() -> String:
	var minutos := mundo.progresso.minutos
	var dia := minutos / 1440
	return Roteiro.fala("mina.data") % [1 + dia / 28, 1 + dia % 28, minutos / 60 % 24, minutos % 60]


func nome(local: int) -> String:
	return {0: "rota.base", TABERNA: "mina.taberna", MINA: "mina.nome"}[local]


func seguinte(local: int) -> int:
	return {0: TABERNA, TABERNA: MINA, MINA: 0}[local]


static func entradas_base() -> Array:
	return CatalogoMobiliario.ENTRADAS_BASE


func legenda(local: int) -> String:
	var rota := Roteiro.fala(nome(local)) + "   ·   T → " + Roteiro.fala(nome(seguinte(local)))
	if local == MINA:
		var concluida := mundo.progresso.completa(Campanha.VIGIA)
		var estado := "mina.incerto.concluida" if concluida else "mina.incerto"
		if quente():
			estado = "mina.aceso.chaleira" if chaleira_na_mina() else "mina.aceso"
		elif frio():
			estado = "mina.apagado.concluida" if concluida else "mina.apagado"
		return rota + "\n" + Roteiro.fala(estado)
	var aviso := "ronda.hud.ativa" if boletim.operacional() else ("ronda.hud.inoperante" if boletim.inoperante() else "mina.horario")
	return rota + "\nBruma + Sol  ♥ %d   ·   " % mundo.progresso.amizade_mina + Roteiro.fala(aviso)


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
			mundo.interativos.append({"nome": "aquecedor-mina", "ponto": sala.position + sala.destaque.position,
				"dica": Roteiro.fala("mina.manometro.dica")})
		else:
			taberna = sala
			mundo.interativos.append({"nome": "quadro-taberna", "ponto": sala.position + sala.destaque.position,
				"dica": Roteiro.fala("mina.quadro.dica")})
	crt = _criar_crt(mina, Vector2i(10, 4), "pc-mina", Roteiro.fala("mina.usar"))
	crt_taberna = _criar_crt(taberna, Vector2i(16, 4), "pc-taberna", Roteiro.fala("ronda.usar"))
	_iluminar(0, aquecedor.estado)
	_iluminar_taberna(0, boletim.estado)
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


func _criar_crt(sala: InteriorPolar, celula: Vector2i, id: String, dica: String) -> Objeto:
	var info: Dictionary = mundo.mapa.objetos_da("crt").front().duplicate()
	info.celula = celula
	var terminal := Objeto.criar(info)
	terminal.position += sala.position
	mundo.add_child(terminal)
	mundo.interativos.append({"nome": id, "ponto": terminal.position, "dica": dica})
	return terminal


func montar_gerador() -> void:
	var sala := mundo.mapa.sala("servidor")
	if sala.is_empty():
		return
	var area: Rect2i = sala["rect"]
	var celula := area.position + Vector2i(1, 2)
	if not mundo.mapa.andavel(celula):
		celula = area.position + Vector2i(2, 2)
	var info: Dictionary = mundo.mapa.objetos_da("crt").front().duplicate()
	info.celula = celula
	crt_gerador = Objeto.criar(info)
	mundo.add_child(crt_gerador)
	mundo.interativos.append({"nome": "pc-gerador", "ponto": crt_gerador.position, "dica": Roteiro.fala("pulso.usar")})
	_iluminar_gerador(0, gerador.estado)


func conversa(id: String) -> String:
	if dupla.Sol.local == dupla.Bruma.local and mundo.progresso.ultimo_cha != mundo.progresso.minutos / 1440:
		return "mina.cha"
	if id == "Bruma":
		return "mina.volta"
	if quente() and dupla.Sol.local == MINA and not mundo.progresso.historia.has("mina.calor"):
		return "mina.calor"
	return "mina.fria"


func fala_atual(cena: String) -> String:
	if cena == "mina.quadro":
		return inspecionar_quadro()
	var concluida := mundo.progresso.completa(Campanha.VIGIA)
	if cena == "mina.fria":
		if quente():
			return Roteiro.fala("mina.sol.taberna" if dupla.has("Sol") and dupla.Sol.local == TABERNA else "mina.sol.quente")
		if frio():
			return Roteiro.fala("mina.sol.reacender" if concluida else "mina.fria")
		return Roteiro.fala("mina.sol.incerta_concluida" if concluida else "mina.sol.incerta")
	if cena == "mina.volta":
		if quente():
			if dupla.has("Bruma") and dupla.Bruma.local == MINA:
				return Roteiro.fala("mina.bruma.mina")
			return Roteiro.fala("mina.bruma.caminho" if _destino("Bruma") == MINA else "mina.bruma.noite")
		if frio():
			if mundo.progresso.historia.has("mina.queda") or concluida:
				return Roteiro.fala("mina.bruma.fria")
			return Roteiro.fala("mina.volta")
		return Roteiro.fala("mina.bruma.incerta_concluida" if concluida else "mina.bruma.incerta")
	return ""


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
	var sol_fria: bool = not juntos and frio() and dupla.Sol.local == MINA and dupla.Sol.ator.entrada.is_zero_approx()
	desconforto = desconforto + delta if sol_fria and livre else 0.0
	var na_mina: bool = juntos and dupla.Sol.local == MINA
	for id: String in dupla:
		var inicio := 1 if id == "Bruma" else 5
		var frase := id
		if juntos and encontro >= inicio and encontro < inicio + 4:
			var chave := ("mina.chaleira" if id == "Bruma" else "mina.conforto") if na_mina else "mina." + id
			frase = Roteiro.fala(chave)
		elif id == "Sol" and sol_fria and desconforto >= 1.0 and desconforto < 5.0:
			frase = Roteiro.fala("mina.arrepio")
		_rotular(id, frase)


func _rotular(id: String, frase: String) -> void:
	var nome_ator: Label = dupla[id].nome
	if nome_ator.text != frase:
		nome_ator.text = frase
		nome_ator.reset_size()
		nome_ator.position.x = -nome_ator.size.x * 0.5


func _physics_process(delta: float) -> void:
	var livre := mundo.roteador.movimento_livre() and not mundo.teatro.rota.viajando
	for id in dupla:
		_andar(id, delta, livre)
	_sincronizar_conforto()
	_conversar(delta, livre)
	if livre:
		relogio += delta
		if relogio >= 5.0:
			relogio -= 5.0
			avancar()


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


func observar(sondas: Variant) -> void:
	if not sondas is Dictionary or not sondas.get("aceso") is bool:
		aquecedor.definir(EstadoEquipamento.Estado.DESCONHECIDO)
	elif sondas.aceso:
		aquecedor.definir(EstadoEquipamento.Estado.OPERACIONAL)
	else:
		aquecedor.definir(EstadoEquipamento.Estado.INOPERANTE)


func observar_ronda(sondas: Variant) -> void:
	if not sondas is Dictionary or not sondas.get("ronda-ativa") is bool:
		boletim.definir(EstadoEquipamento.Estado.DESCONHECIDO)
	elif sondas["ronda-ativa"]:
		boletim.definir(EstadoEquipamento.Estado.OPERACIONAL)
	else:
		boletim.definir(EstadoEquipamento.Estado.INOPERANTE)


func observar_gerador(sondas: Variant) -> void:
	if not sondas is Dictionary or not sondas.get("pulso-ativo") is bool:
		gerador.definir(EstadoEquipamento.Estado.DESCONHECIDO)
	elif sondas["pulso-ativo"]:
		gerador.definir(EstadoEquipamento.Estado.OPERACIONAL)
	else:
		gerador.definir(EstadoEquipamento.Estado.INOPERANTE)


func inspecionar_quadro() -> String:
	var concluida := mundo.progresso.completa(Campanha.RONDA)
	var chave := "ronda.quadro.incerta_concluida" if concluida else "ronda.quadro.incerta"
	if boletim.operacional():
		chave = "ronda.quadro.ativa"
	elif boletim.inoperante():
		chave = "ronda.quadro.inoperante_concluida" if concluida else "ronda.quadro.inoperante"
	return Roteiro.fala("mina.quadro") + "\n\n" + Roteiro.fala(chave)


func inspecionar_aquecedor() -> String:
	var concluida := mundo.progresso.completa(Campanha.VIGIA)
	if quente():
		return Roteiro.fala("mina.manometro.quente_chaleira" if chaleira_na_mina() else "mina.manometro.quente")
	if frio():
		return Roteiro.fala("mina.manometro.frio_concluida" if concluida else "mina.manometro.frio")
	return Roteiro.fala("mina.manometro.incerto_concluida" if concluida else "mina.manometro.incerto")


func quente() -> bool:
	return aquecedor.operacional()


func frio() -> bool:
	return aquecedor.inoperante()


func era_quente(estado: int) -> bool:
	return estado == EstadoEquipamento.Estado.OPERACIONAL


func era_frio(estado: int) -> bool:
	return estado == EstadoEquipamento.Estado.INOPERANTE


func chaleira_na_mina() -> bool:
	if not quente() or not dupla.has("Bruma"):
		return false
	var bruma: Dictionary = dupla.Bruma
	return bruma.local == MINA and bruma.ator.position.distance_to(_posto("Bruma", MINA)) <= 2.0


func _sincronizar_conforto() -> void:
	if mina == null:
		return
	var temp := InteriorPolar.TEMPERATURA_INCERTA
	if quente():
		temp = InteriorPolar.TEMPERATURA_QUENTE
	elif frio():
		temp = InteriorPolar.TEMPERATURA_FRIA
	if mina.definir_conforto(temp, chaleira_na_mina()):
		conforto_mudou.emit()


func _iluminar(_antes: int, _agora: int) -> void:
	encontro = 0.0
	desconforto = 0.0
	if mina == null:
		return
	_sincronizar_conforto()
	var cor := Color.GOLD if quente() else (Color.SALMON if frio() else Color.LIGHT_GRAY)
	crt.indicar(cor)
	if mina.destaque != null:
		mina.destaque.indicar(aquecedor.cor())


func _iluminar_taberna(_antes: int, _agora: int) -> void:
	if taberna == null or crt_taberna == null:
		return
	var cor := boletim.cor()
	crt_taberna.indicar(cor)
	if taberna.destaque != null:
		taberna.destaque.indicar(cor)


func _iluminar_gerador(_antes: int, _agora: int) -> void:
	if crt_gerador != null:
		crt_gerador.indicar(gerador.cor())
