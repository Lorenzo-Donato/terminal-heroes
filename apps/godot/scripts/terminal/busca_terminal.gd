class_name BuscaTerminal
extends PanelContainer
## Barra de busca do terminal (Ctrl+Shift+F). Quem procura é a libghostty-vt, no labd; aqui só se
## digita o termo e se mostra "3 de 12". Digitar já procura (a ocorrência mais recente); Enter vai
## à anterior (mais antiga), Shift+Enter à seguinte, Esc ou Ctrl+Shift+F fecha e devolve o teclado
## ao terminal. O campo é um LineEdit comum: acentos, teclas mortas e AltGr funcionam como em
## qualquer campo de texto.

## Procurar `texto`; para_cima vai ao conteúdo mais antigo.
signal procurar(texto: String, para_cima: bool)
signal fechada

const COR_FUNDO := Color("#16261e")
const COR_BORDA := Color("#85c78a")
const COR_TEXTO := Color("#e6f4d8")
const COR_SEM_RESULTADO := Color("#f0a090")

var campo: LineEdit
var contador: Label


func _init() -> void:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = COR_FUNDO
	estilo.border_color = COR_BORDA
	estilo.set_border_width_all(1)
	estilo.set_content_margin_all(3)
	add_theme_stylebox_override("panel", estilo)
	var linha := HBoxContainer.new()
	add_child(linha)
	var rotulo := Label.new()
	rotulo.text = "Procurar:"
	linha.add_child(rotulo)
	campo = LineEdit.new()
	campo.custom_minimum_size = Vector2(130, 0)
	campo.max_length = ProtocoloLabd.MAXIMO_BUSCA
	campo.placeholder_text = "Enter ↑  Shift+Enter ↓  Esc"
	campo.context_menu_enabled = false
	campo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campo.text_changed.connect(func(texto: String) -> void: procurar.emit(texto, true))
	campo.gui_input.connect(_ao_teclar)
	linha.add_child(campo)
	contador = Label.new()
	contador.custom_minimum_size = Vector2(52, 0)
	contador.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	linha.add_child(contador)
	for rotulado in [rotulo, contador]:
		rotulado.add_theme_color_override("font_color", COR_TEXTO)
		rotulado.add_theme_font_size_override("font_size", 10)
	campo.add_theme_font_size_override("font_size", 10)
	hide()


func abrir() -> void:
	show()
	if campo.is_inside_tree():
		campo.grab_focus()
	campo.select_all()
	if not campo.text.is_empty():
		procurar.emit(campo.text, true)


func fechar() -> void:
	if visible:
		hide()
		fechada.emit()


## O labd respondeu: mostra "n de total" ou que não achou.
func mostrar_resultado(resposta: Dictionary) -> void:
	contador.text = texto_do_contador(resposta)
	var achou := int(resposta.get("linha", -1)) >= 0
	contador.add_theme_color_override("font_color", COR_TEXTO if achou or campo.text.is_empty() else COR_SEM_RESULTADO)


static func texto_do_contador(resposta: Dictionary) -> String:
	if str(resposta.get("texto", "")).is_empty():
		return ""
	if int(resposta.get("linha", -1)) < 0:
		return "nada"
	return "%d de %d" % [int(resposta.get("indice", 0)), int(resposta.get("total", 0))]


func _ao_teclar(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla == null or not tecla.pressed:
		return
	if tecla.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		procurar.emit(campo.text, not tecla.shift_pressed)
	elif tecla.keycode == KEY_ESCAPE or AtalhosTerminal.acao(tecla, false, false) == AtalhosTerminal.BUSCAR:
		fechar()
	else:
		return
	campo.accept_event()
