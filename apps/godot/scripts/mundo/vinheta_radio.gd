class_name VinhetaRadio
extends PanelContainer
## Tomada breve do rádio, sem roubar o foco do teclado.

const ICONE := preload("res://assets/objetos/radio-00.png")
var _texto := Label.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	position.y = 28
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color("#0d2529")
	estilo.border_color = Color("#8db79b")
	estilo.set_border_width_all(1)
	estilo.set_content_margin_all(7)
	add_theme_stylebox_override("panel", estilo)
	var faixa := HBoxContainer.new()
	var icone := TextureRect.new()
	icone.texture = ICONE
	icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icone.custom_minimum_size = Vector2(32, 32)
	icone.texture_filter = TEXTURE_FILTER_NEAREST
	for controle in [faixa, icone, _texto]:
		controle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(faixa)
	faixa.add_child(icone)
	faixa.add_child(_texto)
	_texto.add_theme_font_size_override("font_size", 12)
	hide()


func mostrar() -> void:
	_texto.text = Configuracoes.texto("ESTAÇÃO POLAR\nA base recebeu o sinal", "POLAR STATION\nBase received the signal")
	show()
	modulate.a = 0.0
	var cena := create_tween()
	cena.tween_property(self, "modulate:a", 1.0, 0.2)
	cena.tween_interval(2.2)
	cena.tween_property(self, "modulate:a", 0.0, 0.25)
	cena.tween_callback(hide)
