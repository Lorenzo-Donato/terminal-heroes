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

const COR_TEXTO := Color("#e6f4d8")
const COR_SEM_RESULTADO := Color("#f0a090")

@export var campo: LineEdit
@export var contador: Label


func _ready() -> void:
	campo.max_length = ProtocoloLabd.MAXIMO_BUSCA
	get_node("Linha/Rotulo").text = Configuracoes.texto("Procurar:", "Search:")


func abrir(largura_terminal: float) -> void:
	show()
	focar()
	campo.select_all()
	if not campo.text.is_empty():
		procurar.emit(campo.text, true)
	reset_size()
	size.x = minf(largura_terminal - 8.0, maxf(get_combined_minimum_size().x, 300.0))
	alinhar(largura_terminal)


func focar() -> void:
	if campo.is_inside_tree():
		campo.grab_focus()


func alinhar(largura_terminal: float) -> void:
	position = Vector2(largura_terminal - size.x - 4.0, 4.0)


func _ao_mudar_texto(texto: String) -> void:
	procurar.emit(texto, true)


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
		return Configuracoes.texto("nada", "none")
	return Configuracoes.texto("%d de %d", "%d of %d") % [int(resposta.get("indice", 0)), int(resposta.get("total", 0))]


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
