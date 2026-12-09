class_name TerminalVivo
extends Control
## Desenha a grade de células que o labd envia e manda o teclado de volta (M2).
## A grade chega pronta da libghostty-vt: aqui só há desenho e entrada, nenhuma interpretação de ANSI.
## Roda do mouse e Shift+PageUp/PageDown/Home/End rolam o histórico; arrastar seleciona, clique
## duplo seleciona a palavra, Ctrl+C copia a seleção e Ctrl+V cola (AtalhosTerminal). O botão
## direito copia a seleção ou, sem seleção, cola. Ctrl+= e Ctrl+- mudam o tamanho da letra.

signal sessao_encerrada(codigo: int)
signal falha(motivo: String)
## O labd abriu a sessão e mandou o contexto da missão: host, título e objetivos.
signal missao_aberta(contexto: Dictionary)
## O labd conferiu os objetivos (M5): {"objetivos": [bool, ...], "completa": bool}.
signal validacao(estado: Dictionary)
## O jogador mandou um comando (Enter): bom momento para conferir os objetivos.
signal comando_enviado

const COR_FUNDO := Color("#0c1612")
const COR_TEXTO := Color("#d5e9c2")
const COR_CURSOR := Color("#85c78a")
const COR_SELECAO := Color(0.52, 0.78, 0.54, 0.35)
const COR_BARRA := Color(0.52, 0.78, 0.54, 0.5)
const LINHAS_POR_RODA := 3
const NEGRITO := 1
const SUBLINHADO := 8
const INVERSO := 16
const PISCAR_SEGUNDOS := 0.5
## Respiro entre a borda e o texto.
const MARGEM := 6.0

## O tamanho de letra escolhido com Ctrl+= e Ctrl+- vale para todos os terminais da partida.
static var fonte_escolhida := AtalhosTerminal.FONTE_PADRAO

@export var missao := "treino"
@export var tamanho_fonte := 0  ## 0: o escolhido pelo jogador (fonte_escolhida)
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
## A última tentativa falhou sem abrir sessão: reabrir o terminal tenta de novo.
var _falhou := false
## Seleção em (coluna, linha no histórico): acompanha o texto quando a tela rola.
var _sel_inicio := Vector2i.ZERO
var _sel_fim := Vector2i.ZERO
var _tem_selecao := false
var _arrastando := false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	_fonte = _fonte_mono(400)
	_fonte_negrito = _fonte_mono(700)
	if tamanho_fonte <= 0:
		tamanho_fonte = fonte_escolhida
	_medir_celula()
	resized.connect(_ao_redimensionar)
	if cliente == null:
		cliente = ClienteLabd.new()
		add_child(cliente)
	cliente.mensagem_recebida.connect(_ao_receber)
	cliente.desconectado.connect(func(motivo: String) -> void: falha.emit(motivo))
	falha.connect(_ao_falhar)
	grab_focus()
	if conectar_ao_abrir:
		conectar.call_deferred()


## Inicia o labd e abre a sessão da missão.
func conectar(caminho: String = ClienteLabd.caminho_padrao()) -> void:
	_falhou = false
	_mostrar_aviso("")
	if cliente.iniciar(caminho):
		var t := tamanho_em_celulas()
		_tamanho_enviado = t
		cliente.enviar(ProtocoloLabd.abrir_sessao(missao, t.x, t.y))


## Pede ao labd que confira os objetivos da missão; a resposta chega pelo sinal `validacao`.
func validar() -> void:
	if cliente != null and sessao > 0:
		cliente.enviar(ProtocoloLabd.validar(missao))


## Volta o laboratório ao estado inicial. O labd fecha a sessão (sinal `sessao_encerrada`).
func reiniciar_missao() -> void:
	if cliente != null and sessao > 0:
		cliente.enviar(ProtocoloLabd.reiniciar(missao))


## Esconde o terminal sem fechar a sessão: o shell continua vivo no laboratório e o labd para de
## mandar a grade até `mostrar`.
func ocultar() -> void:
	hide()
	if sessao > 0:
		cliente.enviar(ProtocoloLabd.simples("ocultar", sessao))


func mostrar() -> void:
	show()
	grab_focus()
	if _falhou and conectar_ao_abrir:
		conectar() # a última tentativa não abriu sessão: tenta de novo
	elif sessao > 0:
		cliente.enviar(ProtocoloLabd.simples("mostrar", sessao))


func tamanho_em_celulas() -> Vector2i:
	var util := size - Vector2.ONE * MARGEM * 2.0
	return Vector2i(maxi(10, int(util.x / _celula.x)), maxi(2, int(util.y / _celula.y)))


## Texto visível da grade, linha a linha (usado nos testes de ponta a ponta).
func texto_visivel() -> String:
	var linhas := PackedStringArray()
	for trechos in grade.get("conteudo", []):
		linhas.append(GradeTerminal.texto_da_linha(trechos))
	return "\n".join(linhas)


## Texto selecionado (vazio sem seleção).
func texto_da_selecao() -> String:
	return GradeTerminal.texto_selecionado(grade, _sel_inicio, _sel_fim) if _tem_selecao else ""


## Copia a seleção para a área de transferência. Devolve false se não havia o que copiar.
func copiar() -> bool:
	var texto := texto_da_selecao()
	if texto.is_empty():
		return false
	DisplayServer.clipboard_set(texto)
	limpar_selecao()
	return true


func colar() -> void:
	var texto := DisplayServer.clipboard_get()
	if sessao > 0 and not texto.is_empty():
		cliente.enviar(ProtocoloLabd.colar(sessao, texto))


## Muda o tamanho da letra; a grade se refaz com o novo número de colunas e linhas.
func mudar_fonte(tamanho: int) -> void:
	tamanho = clampi(tamanho, AtalhosTerminal.FONTE_MINIMA, AtalhosTerminal.FONTE_MAXIMA)
	fonte_escolhida = tamanho
	if tamanho == tamanho_fonte:
		return
	tamanho_fonte = tamanho
	_medir_celula()
	_ao_redimensionar()
	queue_redraw()


func limpar_selecao() -> void:
	if _tem_selecao:
		_tem_selecao = false
		queue_redraw()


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
			missao_aberta.emit(mensagem)
		"grade":
			if int(mensagem.get("sessao", 0)) == sessao:
				grade = mensagem
				queue_redraw()
		"sessao_encerrada":
			if int(mensagem.get("sessao", sessao)) == sessao:
				sessao_encerrada.emit(int(mensagem.get("codigo", 0)))
		"validacao":
			if str(mensagem.get("missao", "")) == missao:
				validacao.emit(mensagem)
		"erro":
			falha.emit(str(mensagem.get("motivo", "erro do labd")))


func _ao_falhar(motivo: String) -> void:
	if not cliente.conectado():
		sessao = 0
	_falhou = sessao == 0
	_mostrar_aviso(motivo)


func _mostrar_aviso(motivo: String) -> void:
	_aviso = motivo
	queue_redraw()


func _ao_redimensionar() -> void:
	var t := tamanho_em_celulas()
	if sessao > 0 and t != _tamanho_enviado:
		_tamanho_enviado = t
		cliente.enviar(ProtocoloLabd.redimensionar(sessao, t.x, t.y))


func _gui_input(evento: InputEvent) -> void:
	if sessao == 0:
		return
	if evento is InputEventMouseButton:
		_ao_clicar(evento as InputEventMouseButton)
	elif evento is InputEventMouseMotion and _arrastando:
		_sel_fim = _posicao_na_grade(evento.position)
		_tem_selecao = _sel_fim != _sel_inicio
		queue_redraw()
		accept_event()
	elif evento is InputEventKey:
		_ao_teclar(evento as InputEventKey)


func _ao_teclar(tecla: InputEventKey) -> void:
	if _atalho(AtalhosTerminal.acao(tecla, _tem_selecao)):
		accept_event()
		return
	var rolagem := ProtocoloLabd.rolagem_do_atalho(sessao, tecla, int(grade.get("linhas", 24)))
	if not rolagem.is_empty():
		cliente.enviar(rolagem)
		accept_event()
		return
	var pedido := ProtocoloLabd.teclar(sessao, tecla)
	if pedido.is_empty():
		return
	cliente.enviar(pedido)
	if pedido.get("tecla", "") == "Enter":
		comando_enviado.emit()
	# Digitar volta a vista ao fim (o labd cuida disso) e desfaz a seleção.
	limpar_selecao()
	accept_event()
	_cursor_aceso = true
	_tempo = 0.0


## Executa um atalho do terminal. Devolve false se não era atalho.
func _atalho(acao: String) -> bool:
	match acao:
		"":
			return false
		AtalhosTerminal.COPIAR:
			copiar()
		AtalhosTerminal.COLAR:
			colar()
		_:
			mudar_fonte(AtalhosTerminal.tamanho_fonte(tamanho_fonte, acao))
	return true


func _ao_clicar(botao: InputEventMouseButton) -> void:
	if not botao.pressed and botao.button_index != MOUSE_BUTTON_LEFT:
		return
	match botao.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			cliente.enviar(ProtocoloLabd.rolar(sessao, -LINHAS_POR_RODA))
		MOUSE_BUTTON_WHEEL_DOWN:
			cliente.enviar(ProtocoloLabd.rolar(sessao, LINHAS_POR_RODA))
		MOUSE_BUTTON_RIGHT:
			if not copiar():
				colar()
		MOUSE_BUTTON_LEFT:
			grab_focus()
			if not botao.pressed:
				_arrastando = false
			elif botao.double_click:
				_selecionar_palavra(_posicao_na_grade(botao.position))
			else:
				_sel_inicio = _posicao_na_grade(botao.position)
				_sel_fim = _sel_inicio
				_arrastando = true
				limpar_selecao()
		_:
			return
	accept_event()


func _selecionar_palavra(posicao: Vector2i) -> void:
	var conteudo: Array = grade.get("conteudo", [])
	var linha := posicao.y - GradeTerminal.deslocamento(grade)
	if linha < 0 or linha >= conteudo.size():
		return
	var colunas := GradeTerminal.palavra(conteudo[linha], int(grade.get("colunas", 0)), posicao.x)
	_sel_inicio = Vector2i(colunas.x, posicao.y)
	_sel_fim = Vector2i(colunas.y, posicao.y)
	_tem_selecao = true
	_arrastando = false
	queue_redraw()


## Célula sob um ponto do controle, em (coluna, linha no histórico).
func _posicao_na_grade(ponto: Vector2) -> Vector2i:
	var colunas := maxi(1, int(grade.get("colunas", 1)))
	var linhas := maxi(1, int(grade.get("linhas", 1)))
	var dentro := ponto - Vector2.ONE * MARGEM
	var coluna := clampi(int(dentro.x / _celula.x), 0, colunas - 1)
	var linha := clampi(int(dentro.y / _celula.y), 0, linhas - 1)
	return Vector2i(coluna, GradeTerminal.deslocamento(grade) + linha)


func _process(delta: float) -> void:
	_tempo += delta
	if _tempo >= PISCAR_SEGUNDOS:
		_tempo = 0.0
		_cursor_aceso = not _cursor_aceso
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COR_FUNDO)
	draw_set_transform(Vector2.ONE * MARGEM)
	var linha := 0
	for trechos in grade.get("conteudo", []):
		for trecho in trechos:
			_desenhar_trecho(trecho, linha)
		linha += 1
	_desenhar_selecao()
	_desenhar_cursor()
	draw_set_transform(Vector2.ZERO)
	_desenhar_barra()
	if not _aviso.is_empty():
		var texto := "labd: " + _aviso
		var altura := _fonte.get_multiline_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, size.x, tamanho_fonte).y
		var topo := maxf(0.0, size.y - altura)
		draw_multiline_string(_fonte, Vector2(0, topo + _ascendente), texto, HORIZONTAL_ALIGNMENT_LEFT, size.x, tamanho_fonte, -1, Color("#e07a6e"))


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


func _desenhar_selecao() -> void:
	if not _tem_selecao:
		return
	var pontas := GradeTerminal.ordenar(_sel_inicio, _sel_fim)
	var colunas := int(grade.get("colunas", 0))
	var topo := GradeTerminal.deslocamento(grade)
	var visiveis: int = grade.get("conteudo", []).size()
	for absoluta in range(maxi(pontas[0].y, topo), mini(pontas[1].y, topo + visiveis - 1) + 1):
		var de := pontas[0].x if absoluta == pontas[0].y else 0
		var ate := pontas[1].x if absoluta == pontas[1].y else colunas - 1
		var origem := Vector2(de * _celula.x, (absoluta - topo) * _celula.y)
		draw_rect(Rect2(origem, Vector2((ate - de + 1) * _celula.x, _celula.y)), COR_SELECAO)


## Barra fina à direita enquanto a vista está no histórico: mostra onde se está e lembra que
## digitar (ou Shift+End) volta ao fim.
func _desenhar_barra() -> void:
	if GradeTerminal.no_fim(grade):
		return
	var rolagem: Dictionary = grade["rolagem"]
	var total := maxf(1.0, float(rolagem["total"]))
	var altura := maxf(_celula.y, size.y * float(rolagem["visivel"]) / total)
	var y := (size.y - altura) * float(rolagem["deslocamento"]) / maxf(1.0, total - float(rolagem["visivel"]))
	draw_rect(Rect2(size.x - 4, y, 3, altura), COR_BARRA)
