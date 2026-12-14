class_name CaixaDialogo
extends Panel
## A fala fica disponível enquanto o jogador lê. E avança a leitura, Esc pode fechar.

signal terminou

var brain: PenguinBrain
var lendo_dica := false
var _parceiro := ""
var _pagina := ""
var _rolagem := 0
var _tinha_opcoes := false
var _placa := Sprite2D.new()
var _rosto := TextureRect.new()
var _titulo := Label.new()
var _coluna := VBoxContainer.new()
var _leitura := ScrollContainer.new()
var _fala := Label.new()
var _opcoes := Label.new()
var _continuar := Button.new()


func _ready() -> void:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color("#101e2c")
	estilo.border_color = Color("#85c78a")
	estilo.set_corner_radius_all(12)
	estilo.set_content_margin_all(8)
	add_theme_stylebox_override("panel", estilo)
	clip_contents = true
	_moldura()
	_coluna.position = Vector2(16, 15)
	add_child(_coluna)
	add_child(_rosto)
	_rosto.position = Vector2(21, 12)
	_rosto.size = Vector2(70, 70)
	_rosto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rosto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rosto.hide()
	resized.connect(_encaixar_leitura)
	_coluna.minimum_size_changed.connect(func() -> void: _encaixar_leitura.call_deferred())
	_titulo.add_theme_color_override("font_color", Color("#ffcf79"))
	_titulo.add_theme_font_size_override("font_size", 11)
	_coluna.add_child(_titulo)
	_leitura.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_leitura.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_coluna.add_child(_leitura)
	_fala.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fala.add_theme_font_size_override("font_size", 11)
	_fala.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_leitura.add_child(_fala)
	_opcoes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_opcoes.add_theme_color_override("font_color", Color("#f5da92"))
	_opcoes.add_theme_font_size_override("font_size", 11)
	_opcoes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_opcoes.hide()
	_coluna.add_child(_opcoes)
	_continuar.text = CatalogoIdiomas.localizar("E / Enter · Continuar    ↑/↓ · Ler    Esc · Fechar")
	_continuar.add_theme_font_size_override("font_size", 9)
	_continuar.focus_mode = Control.FOCUS_NONE
	_continuar.pressed.connect(avancar)
	_coluna.add_child(_continuar)
	hide()


func _moldura() -> void:
	var borda := NinePatchRect.new()
	borda.texture = preload("res://assets/ui/dialogo.png")
	borda.region_rect = Rect2(24, 72, 217, 121)
	borda.draw_center = false
	for lado in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		borda.set_patch_margin(lado, 32)
	borda.scale = Vector2.ONE * 0.5
	borda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(borda)
	_placa.texture = preload("res://assets/ui/retrato.png")
	_placa.region_enabled = true
	_placa.region_rect = Rect2(103, 49, 134, 163)
	_placa.scale = Vector2(0.59, 0.49)
	_placa.position = Vector2(56, 56)
	add_child(_placa)
	_placa.hide()
	resized.connect(func() -> void: borda.size = size * 2)
	borda.size = size * 2


func apresentar(titulo: String, texto: String, ator := "") -> void:
	lendo_dica = false
	_parceiro = ""
	if brain != null and brain.apoio(ator) != null:
		_parceiro = ator
		var tecla := "Ctrl+Shift+F1" if Controles.funcoes_com_modificador else "F1"
		titulo += "    " + tecla + " · " + Roteiro.fala("brain.ajuda")
	_opcoes.hide()
	_placa.hide()
	_rosto.hide()
	_encaixar_leitura()
	_titulo.text = titulo
	_fala.text = texto
	_leitura.scroll_vertical = 0


func pedir_dica() -> void:
	if _parceiro.is_empty():
		return
	var pista := brain.dica(_parceiro)
	if pista.is_empty():
		return
	if not lendo_dica:
		_pagina = _fala.text
		_rolagem = _leitura.scroll_vertical
		_tinha_opcoes = _opcoes.visible
	lendo_dica = true
	_opcoes.hide()
	_fala.text = pista
	_leitura.scroll_vertical = 0


func voltar_da_dica() -> void:
	lendo_dica = false
	_fala.text = _pagina
	_opcoes.visible = _tinha_opcoes
	_leitura.set_deferred("scroll_vertical", _rolagem)


func retrato(pinguim: Pinguim) -> void:
	if pinguim == null or size.x < 360:
		return
	_rosto.texture = pinguim.sprite.sprite_frames.get_frame_texture("parado_sul", 0)
	_placa.show()
	_rosto.show()
	_encaixar_leitura()


func opcoes(alternativas: Array, selecionada: int) -> void:
	_opcoes.visible = not alternativas.is_empty()
	if _opcoes.visible:
		var itens := PackedStringArray(alternativas)
		itens[selecionada] = "[ " + itens[selecionada] + " ]"
		_opcoes.text = "←  " + "  ·  ".join(itens) + "  →"


func texto_visivel() -> String:
	return _fala.text if visible else ""


func posicionar(tela: Vector2) -> void:
	var largura := minf(500, tela.x - 24)
	var altura := clampf(tela.y * 0.43, 112, 200)
	position = Vector2(roundf((tela.x - largura) * 0.5), tela.y - altura - 12)
	size = Vector2(largura, altura)


func _encaixar_leitura() -> void:
	var margem := 103.0 if _rosto.visible else 16.0
	_coluna.position.x = margem
	_coluna.size = size - Vector2(margem + 16, 30)


func rolar(direcao: int) -> void:
	_leitura.scroll_vertical += direcao * maxi(24, int(_leitura.size.y) - 12)


func avancar() -> void:
	var barra := _leitura.get_v_scroll_bar()
	if barra.value + barra.page < barra.max_value - 1:
		rolar(1)
	elif lendo_dica:
		voltar_da_dica()
	else:
		terminou.emit()
