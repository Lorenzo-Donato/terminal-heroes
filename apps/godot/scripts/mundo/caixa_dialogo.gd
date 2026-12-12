class_name CaixaDialogo
extends Panel
## A fala fica disponível enquanto o jogador lê. E avança a leitura, Esc pode fechar.

signal terminou

var _titulo := Label.new()
var _coluna := VBoxContainer.new()
var _leitura := ScrollContainer.new()
var _fala := Label.new()
var _continuar := Button.new()


func _ready() -> void:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color("#101d19")
	estilo.border_color = Color("#85c78a")
	estilo.set_border_width_all(1)
	estilo.set_content_margin_all(8)
	add_theme_stylebox_override("panel", estilo)
	clip_contents = true
	_coluna.position = Vector2(8, 8)
	add_child(_coluna)
	resized.connect(_encaixar_leitura)
	_coluna.minimum_size_changed.connect(func() -> void: _encaixar_leitura.call_deferred())
	_titulo.add_theme_color_override("font_color", Color("#85c78a"))
	_titulo.add_theme_font_size_override("font_size", 11)
	_coluna.add_child(_titulo)
	_leitura.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_leitura.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_coluna.add_child(_leitura)
	_fala.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fala.add_theme_font_size_override("font_size", 10)
	_fala.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_leitura.add_child(_fala)
	_continuar.text = Configuracoes.localizar("E / Enter · Continuar    ↑/↓ · Ler    Esc · Fechar")
	_continuar.add_theme_font_size_override("font_size", 8)
	_continuar.focus_mode = Control.FOCUS_NONE
	_continuar.pressed.connect(avancar)
	_coluna.add_child(_continuar)
	hide()


func apresentar(titulo: String, texto: String) -> void:
	_titulo.text = titulo
	_fala.text = texto
	_leitura.scroll_vertical = 0


func texto_visivel() -> String:
	return _fala.text if visible else ""


func posicionar(tela: Vector2) -> void:
	var largura := minf(500, tela.x - 24)
	var altura := clampf(tela.y * 0.43, 112, 200)
	position = Vector2(roundf((tela.x - largura) * 0.5), tela.y - altura - 12)
	size = Vector2(largura, altura)


func _encaixar_leitura() -> void:
	_coluna.size = size - Vector2(16, 16)


func rolar(direcao: int) -> void:
	_leitura.scroll_vertical += direcao * maxi(24, int(_leitura.size.y) - 12)


func avancar() -> void:
	var barra := _leitura.get_v_scroll_bar()
	if barra.value + barra.page < barra.max_value - 1:
		rolar(1)
	else:
		terminou.emit()
