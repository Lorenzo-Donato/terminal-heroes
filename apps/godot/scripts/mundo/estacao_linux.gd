class_name EstacaoLinux
extends Node
## A posição no mapa e o diretório de trabalho do shell são independentes.
const BASE := Vector2(7168, 0)
const ROTEIRO := ["/home", "/", "/var", "/var/log", "/etc", "/tmp", "/dev", "/proc",
	"/srv", "/usr/local", "/root", "/home/penguin"]
var mundo: Estacao
var mapa: Mapa
var ativa := false
var etapa := 0
var placas := {}
var leituras := []
var _camera: Camera2D
var _volta: Vector2
var _posicao: Vector2
var _hud := Label.new()
var _anterior := Vector2i(-1, -1)
var _pasta := ""
var _visitadas := {}
var _painel: CanvasItem
var _registro := PackedStringArray()
var _passagens := 0
var _rascunho := false


func instalar(estacao: Estacao, camera: Camera2D, painel: CanvasItem) -> void:
	mundo = estacao
	_camera = camera
	_painel = painel
	mundo.add_child(self)
	painel.get_parent().add_child(_hud)
	_hud.position = Vector2(8, 6)
	_hud.add_theme_font_size_override("font_size", 11)
	_hud.add_theme_color_override("font_color", Color("#f4ebc3"))
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color("#081a29ef")
	fundo.set_content_margin_all(5)
	fundo.set_corner_radius_all(4)
	_hud.add_theme_stylebox_override("normal", fundo)
	_hud.hide()
	mundo.roteador.mudou.connect(_contexto)
	set_process(false)


func _contexto(_antes: int, _agora: int) -> void:
	_hud.visible = ativa and mundo.roteador.movimento_livre()
	if ativa:
		_painel.hide()


func tratar(tecla: InputEvent) -> bool:
	if not mundo.roteador.movimento_livre() or not tecla is InputEventKey:
		return false
	if not tecla.is_pressed() or tecla.is_echo() or tecla.get_modifiers_mask() != 0:
		return false
	if tecla.keycode == KEY_L:
		alternar()
		return true
	if not ativa:
		return false
	if tecla.keycode == KEY_T:
		_atualizar()
		mundo.objetivo.sala_linux = _destino()
		mundo.abrir_terminal(Campanha.LINUX, "pc-atlas")
		if mundo.roteador.no_terminal():
			mundo._desenhar_painel()
			mundo.objetivo.leitura.scroll_vertical = 0
		return true
	if tecla.keycode == KEY_F1:
		_falar(_texto("nome"), _texto("inicio"))
		return true
	if tecla.is_action("interagir"):
		consultar()
		return true
	return tecla.keycode == KEY_G


func alternar() -> void:
	var primeira := mapa == null
	if primeira:
		_montar()
	ativa = not ativa
	if ativa:
		_volta = mundo.jogador.position
	else:
		_posicao = mundo.jogador.position
		_rascunho = false
		_passagens = 0
		_visitadas.erase("/tmp")
		observar(leituras)
	mundo.jogador.position = _posicao if ativa else _volta
	mundo.jogador.entrada = Vector2.ZERO
	_camera.limit_left = int(BASE.x) if ativa else 0
	_camera.limit_right = _camera.limit_left + (mapa.largura if ativa else mundo.mapa.largura) * GerenciadorTiles.PECA
	_camera.reset_smoothing()
	_painel.visible = not ativa
	set_process(ativa)
	mundo._ao_mudar_contexto(mundo.roteador.atual, mundo.roteador.atual)
	_contexto(0, 0)
	if ativa:
		_atualizar()
	if primeira:
		_falar(_texto("nome"), _texto("inicio"))


func _montar() -> void:
	mapa = PlantaLinux.gerar()
	_posicao = BASE + GerenciadorTiles.centro(mapa.inicio)
	var terreno := TerrenoEstacao.desenhar(mapa, mundo.tiles)
	terreno.position = BASE
	mundo.add_child(terreno)
	for info in mapa.objetos:
		var objeto := Objeto.criar(info)
		objeto.position += BASE
		mundo.add_child(objeto)
	for sala in mapa.salas:
		var placa := Label.new()
		placa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		placa.size = Vector2(96, 16)
		placa.add_theme_font_size_override("font_size", 11)
		placa.add_theme_constant_override("outline_size", 4)
		placa.add_theme_color_override("font_outline_color", Color("#071425"))
		var centro := GerenciadorTiles.centro(sala.porta) - Vector2(68, 0)
		var fundo := StyleBoxFlat.new()
		fundo.bg_color = Color("#0b2030")
		fundo.set_corner_radius_all(4)
		fundo.border_color = Color("#6693a2")
		fundo.set_border_width_all(1)
		placa.add_theme_stylebox_override("normal", fundo)
		if sala.nome == "/":
			centro = GerenciadorTiles.centro(Vector2i(30, 18))
		placa.position = BASE + centro - Vector2(48, 9)
		placa.z_index = 3
		mundo.add_child(placa)
		placas[sala.nome] = placa
	observar(leituras)


func observar(valores: Array) -> void:
	leituras = valores.duplicate() if valores.size() == PlantaLinux.MARCOS.size() else []
	for nome in placas:
		var i := PlantaLinux.MARCOS.find(nome)
		var placa: Label = placas[nome]
		placa.text = nome
		placa.modulate = Color("#ffdc94")
		if i >= 0:
			var lido: Variant = null if leituras.is_empty() else leituras[i]
			placa.text = ("%s  " % ("?" if lido == null else ("✓" if lido else "○"))) + nome
			placa.modulate = Color.AQUAMARINE if lido == true else Color.WHITE
		elif nome == "/root":
			placa.text = "×  /root"
			placa.modulate = Color.SALMON
		elif _visitadas.has(nome):
			placa.text = "•  " + nome


func _process(_delta: float) -> void:
	var ponto := GerenciadorTiles.celula_de(mundo.jogador.position - BASE)
	if ponto != _anterior:
		_atualizar()


func _atualizar() -> void:
	_anterior = GerenciadorTiles.celula_de(mundo.jogador.position - BASE)
	var nome := PlantaLinux.pasta(mapa, _anterior)
	if _pasta != nome:
		_pasta = nome
		_passagens += 1
		_registro.append(nome)
		if _registro.size() > 5:
			_registro.remove_at(0)
	var dica := _texto("fim")
	if etapa < ROTEIRO.size():
		var alvo: String = ROTEIRO[etapa]
		var seta := "[ E ]" if alvo == _destino() else PlantaLinux.direcao(mapa, _anterior, alvo)
		dica = "%d/%d   %s   %s" % [etapa + 1, ROTEIRO.size(), seta, _texto("pista" + alvo)]
	_hud.text = _texto("local") % _pasta + "\n" + dica + "\n" + _texto("teclas")


func _destino() -> String:
	if _anterior == mapa.sala("/root").porta + Vector2i.UP:
		return "/root"
	return _pasta


func consultar() -> void:
	_atualizar()
	var nome := _destino()
	var titulo := nome
	if etapa < ROTEIRO.size() and nome == ROTEIRO[etapa]:
		titulo = _texto("acerto") % nome
		etapa += 1
		mundo._radio.sons.tocar(SonsEstacao.Efeito.OBJETIVO)
	_visitadas[nome] = true
	observar(leituras)
	var texto := _texto(nome) + _experimento(nome)
	if nome != "/root":
		texto += "\n" + _texto("pai") % [nome, PlantaLinux.pai(nome)]
	if etapa == ROTEIRO.size():
		texto += "\n" + _texto("fim")
	_falar(titulo, texto)
	_atualizar()


## Experimentos do mapa. Nenhuma visita modifica arquivos no laboratório.
func _experimento(nome: String) -> String:
	match nome:
		"/tmp":
			var chave := "encontrado" if _rascunho else "rascunho"
			_rascunho = true
			return "\n" + _texto(chave)
		"/var/log":
			return "\n" + _texto("rastro") % " → ".join(_registro)
		"/run":
			return "\n" + _texto("turno") % _passagens
		"/dev":
			if _rascunho:
				return "\n" + _texto("descarte")
	return ""


func _falar(titulo: String, texto: String) -> void:
	mundo._caixa.apresentar(titulo, texto)
	mundo.roteador.ir(RoteadorEntrada.Contexto.DIALOGO)


static func _texto(chave: String) -> String:
	return Roteiro.fala("atlas." + chave)
