class_name TerminalVivo
extends Control
## Desenha a grade de células que o labd envia e manda o teclado de volta (M2).
## A grade chega pronta da libghostty-vt: aqui só há desenho e entrada, nenhuma interpretação de ANSI.

signal sessao_encerrada(codigo: int)
signal falha(motivo: String)

const COR_FUNDO := Color("#0c1612")
const COR_TEXTO := Color("#d5e9c2")
const COR_CURSOR := Color("#85c78a")
const NEGRITO := 1
const SUBLINHADO := 8
const INVERSO := 16
const PISCAR_SEGUNDOS := 0.5

@export var missao := "treino"
@export var tamanho_fonte := 12
## Inicia o labd e abre a sessão assim que entra na árvore (desligado nos testes).
@export var conectar_ao_abrir := true

var cliente: ClienteLabd
var sessao := 0
var grade := {}
var _fonte: Font
var _fonte_negrito: Font
var _celula := Vector2(7, 14)
var _ascendente := 11.0
var _tempo := 0.0
var _cursor_aceso := true
var _tamanho_enviado := Vector2i.ZERO
var _aviso := ""


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	_fonte = _fonte_mono(400)
	_fonte_negrito = _fonte_mono(700)
	_medir_celula()
	resized.connect(_ao_redimensionar)
	if cliente == null:
		cliente = ClienteLabd.new()
		add_child(cliente)
	cliente.mensagem_recebida.connect(_ao_receber)
	cliente.desconectado.connect(func(motivo: String) -> void: falha.emit(motivo))
	falha.connect(_mostrar_aviso)
	grab_focus()
	if conectar_ao_abrir:
		conectar.call_deferred()


## Inicia o labd e abre a sessão da missão.
func conectar(caminho: String = ClienteLabd.caminho_padrao()) -> void:
	if cliente.iniciar(caminho):
		var t := tamanho_em_celulas()
		_tamanho_enviado = t
		cliente.enviar(ProtocoloLabd.abrir_sessao(missao, t.x, t.y))


func tamanho_em_celulas() -> Vector2i:
	return Vector2i(maxi(10, int(size.x / _celula.x)), maxi(2, int(size.y / _celula.y)))


## Texto visível da grade, linha a linha (usado nos testes de ponta a ponta).
func texto_visivel() -> String:
	var linhas := PackedStringArray()
	for trechos in grade.get("conteudo", []):
		linhas.append(GradeTerminal.texto_da_linha(trechos))
	return "\n".join(linhas)


func _fonte_mono(peso: int) -> SystemFont:
	var fonte := SystemFont.new()
	fonte.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "Menlo", "Consolas", "monospace"])
	fonte.font_weight = peso
	fonte.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	return fonte


func _medir_celula() -> void:
	var largura := _fonte.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte).x
	_celula = Vector2(ceilf(largura), ceilf(_fonte.get_height(tamanho_fonte)))
	_ascendente = _fonte.get_ascent(tamanho_fonte)


func _ao_receber(mensagem: Dictionary) -> void:
	match mensagem.get("tipo", ""):
		"sessao_aberta":
			sessao = int(mensagem["sessao"])
		"grade":
			if int(mensagem.get("sessao", 0)) == sessao:
				grade = mensagem
				queue_redraw()
		"sessao_encerrada":
			sessao_encerrada.emit(int(mensagem.get("codigo", 0)))
		"erro":
			falha.emit(str(mensagem.get("motivo", "erro do labd")))


func _mostrar_aviso(motivo: String) -> void:
	_aviso = motivo
	queue_redraw()


func _ao_redimensionar() -> void:
	var t := tamanho_em_celulas()
	if sessao > 0 and t != _tamanho_enviado:
		_tamanho_enviado = t
		cliente.enviar(ProtocoloLabd.redimensionar(sessao, t.x, t.y))


func _gui_input(evento: InputEvent) -> void:
	if sessao == 0 or not evento is InputEventKey:
		return
	var tecla := evento as InputEventKey
	if tecla.pressed and tecla.ctrl_pressed and tecla.shift_pressed and tecla.keycode == KEY_V:
		cliente.enviar(ProtocoloLabd.colar(sessao, DisplayServer.clipboard_get()))
	else:
		var pedido := ProtocoloLabd.teclar(sessao, tecla)
		if pedido.is_empty():
			return
		cliente.enviar(pedido)
	accept_event()
	_cursor_aceso = true
	_tempo = 0.0


func _process(delta: float) -> void:
	_tempo += delta
	if _tempo >= PISCAR_SEGUNDOS:
		_tempo = 0.0
		_cursor_aceso = not _cursor_aceso
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COR_FUNDO)
	var linha := 0
	for trechos in grade.get("conteudo", []):
		for trecho in trechos:
			_desenhar_trecho(trecho, linha)
		linha += 1
	_desenhar_cursor()
	if not _aviso.is_empty():
		var y := size.y - _celula.y + _ascendente
		draw_string(_fonte, Vector2(0, y), "labd: " + _aviso, HORIZONTAL_ALIGNMENT_LEFT, size.x, tamanho_fonte, Color("#e07a6e"))


func _desenhar_trecho(trecho: Dictionary, linha: int) -> void:
	var estilo := int(trecho.get("e", 0))
	var frente := ProtocoloLabd.cor(trecho.get("f"), COR_TEXTO)
	var fundo := ProtocoloLabd.cor(trecho.get("b"), COR_FUNDO)
	if estilo & INVERSO:
		var troca := frente
		frente = fundo
		fundo = troca
	var largura := int(trecho.get("l", 1))
	var texto := str(trecho.get("t", ""))
	var origem := Vector2(int(trecho.get("c", 0)) * _celula.x, linha * _celula.y)
	var extensao := Vector2(texto.length() * largura * _celula.x, _celula.y)
	if fundo != COR_FUNDO:
		draw_rect(Rect2(origem, extensao), fundo)
	var fonte := _fonte_negrito if estilo & NEGRITO else _fonte
	for i in texto.length():
		var posicao := origem + Vector2(i * largura * _celula.x, _ascendente)
		draw_string(fonte, posicao, texto[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte, frente)
	if estilo & SUBLINHADO:
		var y := origem.y + _celula.y - 1
		draw_line(Vector2(origem.x, y), Vector2(origem.x + extensao.x, y), frente)


func _desenhar_cursor() -> void:
	var cursor: Dictionary = grade.get("cursor", {})
	if cursor.is_empty() or not cursor.get("visivel", false) or not (_cursor_aceso and has_focus()):
		return
	var origem := Vector2(int(cursor["coluna"]) * _celula.x, int(cursor["linha"]) * _celula.y)
	draw_rect(Rect2(origem, _celula), Color(COR_CURSOR, 0.7))
