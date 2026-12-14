class_name TerminalVivo
extends Control
## Desenha a grade de células que o labd envia e manda o teclado de volta (M2).
## A grade chega pronta da libghostty-vt: aqui só há desenho e entrada, nenhuma interpretação de ANSI.
## Teclado primeiro (ADR 0013): os atalhos do emulador ficam em AtalhosTerminal, separados dos do
## shell. Shift+PgUp/PgDn/↑/↓/Home/End rolam o histórico; Ctrl+Shift+F procura (BuscaTerminal);
## Ctrl+Shift+Espaço seleciona pelo teclado (ModoSelecao); Ctrl+Shift+C/V copiam e colam;
## Ctrl+Shift+H mostra a referência. O mouse continua valendo: roda rola, arrastar seleciona,
## clique duplo pega a palavra, botão direito copia ou cola. Copiar além da tela pede o texto ao
## labd ("trecho"). A área de transferência só é lida ou escrita por um gesto do jogador: nada que
## um programa do laboratório escreva chega a ela (OSC 52 é ignorado no labd).

signal sessao_encerrada(codigo: int)
signal falha(motivo: String)
## O labd abriu a sessão e mandou o contexto da missão: host, título e objetivos.
signal missao_aberta(contexto: Dictionary)
## O labd conferiu os objetivos (M5): {"objetivos": [bool, ...], "completa": bool}.
signal validacao(estado: Dictionary)
## O jogador mandou um comando (Enter): bom momento para conferir os objetivos.
signal comando_enviado
signal reinicio_solicitado
## Ctrl+Shift+P: o jogador quer só o terminal, sem painéis (quem decide o layout é a estação).
signal pediu_purista
## O jogador mudou o tamanho da letra pelo teclado (para guardar nas preferências).
signal fonte_mudou(tamanho: int)

const TEMAS := {
	false: {"fundo": Color("#0c1612"), "texto": Color("#d5e9c2"), "cursor": Color("#85c78a"),
		"selecao": Color(0.52, 0.78, 0.54, 0.35), "destaque": Color(0.95, 0.78, 0.3, 0.45)},
	true: {"fundo": Color("#000000"), "texto": Color("#f4fff0"), "cursor": Color("#b8ffb0"),
		"selecao": Color(0.6, 0.9, 1.0, 0.45), "destaque": Color(1.0, 0.85, 0.2, 0.6)},
}
const COR_AVISO := Color("#e07a6e")
const LINHAS_POR_RODA := 3
const NEGRITO := 1
const SUBLINHADO := 8
const INVERSO := 16
const PISCAR_SEGUNDOS := 0.5
## Respiro entre a borda e o texto.
const MARGEM := 6.0
const ALTURA_STATUS := 19.0
const ESTILOS_CURSOR := ["bloco", "barra", "sublinhado"]

## Preferências que valem para todos os terminais da partida (Configuracoes as aplica).
static var fonte_escolhida := AtalhosTerminal.FONTE_PADRAO
static var estilo_cursor := "bloco"
static var cursor_pisca := true
static var alto_contraste := false
## Modo purista: a estação recolhe painéis e dicas e deixa só o terminal (Ctrl+Shift+P).
static var purista := false

@export var missao := "treino"
@export var identidade := ""
@export var tamanho_fonte := 0  ## 0: o escolhido pelo jogador (fonte_escolhida)
## Inicia o labd e abre a sessão assim que entra na árvore (desligado nos testes).
@export var conectar_ao_abrir := true

var cliente: ClienteLabd
var sessao := 0
var grade := {}
var _fundo: Node2D
var _linhas_renderizadas: Array[Node2D] = []
var _contraste_desenhado := alto_contraste
const CENA_BUSCA := "res://cenas/terminal/busca.tscn"

var busca: BuscaTerminal
var modo := ModoSelecao.new()
## Última ocorrência que a busca selecionou: {"linha", "coluna", "comprimento"} ou {}.
var achado := {}
## Chegou saída enquanto o jogador lia o histórico (aviso "nova saída" até voltar ao fim).
var nova_saida := false
var referencia_visivel := false
var _fonte: Font
var _fonte_negrito: Font
var _celula := Vector2(7, 14)
var _ascendente := 11.0
## A fonte avança exatamente uma célula por caractere ASCII: um trecho ASCII sai num draw_string só.
var _avanco_exato := false
var _tempo := 0.0
var _cursor_aceso := true
var _tamanho_enviado := Vector2i.ZERO
var _aviso := ""
## A última tentativa falhou sem abrir sessão: reabrir o terminal tenta de novo.
var _falhou := false
var _abrindo := false
var _reiniciando := false
## Seleção em (coluna, linha no histórico): acompanha o texto quando a tela rola.
var _sel_inicio := Vector2i.ZERO
var _sel_fim := Vector2i.ZERO
var _tem_selecao := false
var _arrastando := false
## Seleção que espera o texto do labd para ir à área de transferência.
var _copia_pendente: Array = []
var _total_visto := 0


func _init() -> void:
	var cena_busca := load(CENA_BUSCA) as PackedScene
	busca = cena_busca.instantiate()
	busca.procurar.connect(procurar)
	busca.fechada.connect(_ao_fechar_busca)
	add_child(busca)


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	_fundo = Node2D.new()
	_fundo.show_behind_parent = true
	_fundo.draw.connect(_desenhar_fundo)
	add_child(_fundo)
	resized.connect(_fundo.queue_redraw)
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
	cliente.desconectado.connect(_ao_desconectar)
	falha.connect(_ao_falhar)
	grab_focus()
	if conectar_ao_abrir:
		conectar.call_deferred()


## Reaproveita a conexão da estação e abre somente a sessão desta missão.
func conectar(caminho: String = ClienteLabd.caminho_padrao()) -> void:
	if _abrindo or sessao > 0 or is_queued_for_deletion():
		return
	_abrindo = true
	_falhou = false
	_mostrar_aviso(CatalogoIdiomas.localizar("Abrindo terminal…"))
	if cliente.conectado() or cliente.iniciar(caminho):
		var t := tamanho_em_celulas()
		_tamanho_enviado = t
		cliente.enviar(ProtocoloLabd.abrir_sessao(missao, t.x, t.y, identidade))


## Solta o PTY e os sinais deste terminal. O cliente da estação continua pronto para outra missão.
func liberar_sessao() -> void:
	if cliente.mensagem_recebida.is_connected(_ao_receber):
		cliente.mensagem_recebida.disconnect(_ao_receber)
	if cliente.desconectado.is_connected(_ao_desconectar):
		cliente.desconectado.disconnect(_ao_desconectar)
	if sessao > 0 and cliente.conectado():
		cliente.enviar(ProtocoloLabd.simples("fechar", sessao))
	sessao = 0


## Pede ao labd que confira os objetivos da missão; a resposta chega pelo sinal `validacao`.
func validar() -> void:
	if cliente != null and sessao > 0 and not _reiniciando:
		cliente.enviar(ProtocoloLabd.validar(missao, sessao))


## Volta o laboratório ao estado inicial. O labd fecha a sessão (sinal `sessao_encerrada`).
func reiniciar_missao() -> void:
	if cliente != null and sessao > 0 and not _reiniciando:
		_reiniciando = true
		reinicio_solicitado.emit()
		cliente.enviar(ProtocoloLabd.reiniciar(missao))


## Esconde o terminal sem fechar a sessão: o shell, o histórico e a posição da vista continuam
## vivos no labd, que só para de mandar a grade até `mostrar`.
func ocultar() -> void:
	hide()
	if sessao > 0:
		cliente.enviar(ProtocoloLabd.simples("ocultar", sessao))


func mostrar() -> void:
	show()
	if busca.visible:
		busca.focar()
	else:
		grab_focus()
	if _falhou and conectar_ao_abrir:
		conectar() # a última tentativa não abriu sessão: tenta de novo
	elif sessao > 0:
		cliente.enviar(ProtocoloLabd.simples("mostrar", sessao))


func tamanho_em_celulas() -> Vector2i:
	var util := size - _origem_grade() - Vector2(MARGEM, ALTURA_STATUS)
	return Vector2i(maxi(10, int(util.x / _celula.x)), maxi(2, int(util.y / _celula.y)))


func _origem_grade() -> Vector2:
	var altura_busca := busca.position.y + busca.size.y if busca.visible else 0.0
	return Vector2(MARGEM, MARGEM + altura_busca)


func abertura_pendente() -> bool:
	return _abrindo


## Texto visível da grade, linha a linha (usado nos testes de ponta a ponta).
func texto_visivel() -> String:
	var linhas := PackedStringArray()
	for trechos in grade.get("conteudo", []):
		linhas.append(GradeTerminal.texto_da_linha(trechos))
	return "\n".join(linhas)


## Texto selecionado, só das linhas na tela (vazio sem seleção).
func texto_da_selecao() -> String:
	return GradeTerminal.texto_selecionado(grade, _sel_inicio, _sel_fim) if _tem_selecao else ""


## Copia a seleção para a área de transferência. Se ela passa da tela, pede o texto ao labd e
## copia quando ele chegar. Devolve false se não havia o que copiar.
func copiar() -> bool:
	if not _tem_selecao:
		return false
	copiar_intervalo(_sel_inicio, _sel_fim)
	limpar_selecao()
	return true


func copiar_intervalo(a: Vector2i, b: Vector2i) -> void:
	if GradeTerminal.selecao_visivel(grade, a, b):
		_para_area_de_transferencia(GradeTerminal.texto_selecionado(grade, a, b))
	elif sessao > 0:
		_copia_pendente = [a, b]
		cliente.enviar(ProtocoloLabd.trecho(sessao, mini(a.y, b.y), maxi(a.y, b.y)))


func colar() -> void:
	var texto := DisplayServer.clipboard_get()
	if sessao > 0 and not texto.is_empty():
		cliente.enviar(ProtocoloLabd.colar(sessao, texto))


## Procura no histórico (a barra de busca chama). A resposta chega como "busca".
func procurar(texto: String, para_cima := true) -> void:
	if sessao == 0:
		return
	if texto.is_empty():
		achado = {}
		busca.mostrar_resultado({})
		queue_redraw()
	cliente.enviar(ProtocoloLabd.buscar(sessao, texto, para_cima))


func abrir_busca() -> void:
	modo.sair()
	busca.abrir(size.x)
	_ao_redimensionar()


## Muda o tamanho da letra; a grade se refaz com o novo número de colunas e linhas.
func mudar_fonte(tamanho: int) -> void:
	tamanho = clampi(tamanho, AtalhosTerminal.FONTE_MINIMA, AtalhosTerminal.FONTE_MAXIMA)
	fonte_escolhida = tamanho
	if tamanho == tamanho_fonte:
		return
	tamanho_fonte = tamanho
	_medir_celula()
	_atualizar_linhas([])
	_ao_redimensionar()
	queue_redraw()
	fonte_mudou.emit(tamanho)


func limpar_selecao() -> void:
	if _tem_selecao:
		_tem_selecao = false
		queue_redraw()


func tema() -> Dictionary:
	return TEMAS[alto_contraste]


func _fonte_mono(peso: int) -> SystemFont:
	var fonte := SystemFont.new()
	fonte.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "Menlo", "Consolas", "monospace"])
	fonte.font_weight = peso
	fonte.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	fonte.hinting = TextServer.HINTING_LIGHT
	return fonte


func _medir_celula() -> void:
	var largura := _fonte.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte).x
	_celula = Vector2(ceilf(largura), ceilf(_fonte.get_height(tamanho_fonte)))
	_ascendente = _fonte.get_ascent(tamanho_fonte)
	var amostra := _fonte.get_string_size("Mi_W.@", HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte).x
	_avanco_exato = is_equal_approx(amostra, _celula.x * 6.0)


func _ao_receber(mensagem: Dictionary) -> void:
	var tipo := str(mensagem.get("tipo", ""))
	if tipo == "sessao_aberta":
		if not _resposta_do_terminal(mensagem) or str(mensagem.get("missao", missao)) != missao:
			return
		_abrindo = false
		_reiniciando = false
		_falhou = false
		sessao = int(mensagem["sessao"])
		_ao_redimensionar()
		_mostrar_aviso("")
		if not visible:
			cliente.enviar(ProtocoloLabd.simples("ocultar", sessao))
		missao_aberta.emit(mensagem)
	elif tipo == "validacao":
		var sessao_validada := int(mensagem.get("sessao", sessao))
		if not _reiniciando and sessao_validada == sessao and str(mensagem.get("missao", "")) == missao:
			validacao.emit(mensagem)
	elif tipo == "erro":
		if _erro_desta_sessao(mensagem):
			falha.emit(str(mensagem.get("motivo", "erro do labd")))
	elif int(mensagem.get("sessao", sessao)) == sessao:
		_mensagem_da_sessao(tipo, mensagem)


func _resposta_do_terminal(mensagem: Dictionary) -> bool:
	if identidade.is_empty():
		return true
	return str(mensagem.get("terminal", "crt")) == identidade


func _erro_desta_sessao(mensagem: Dictionary) -> bool:
	if mensagem.has("terminal"):
		return _abrindo and _resposta_do_terminal(mensagem)
	return int(mensagem.get("sessao", sessao)) == sessao


func _mensagem_da_sessao(tipo: String, mensagem: Dictionary) -> void:
	match tipo:
		"grade":
			_nova_grade(mensagem)
		"busca":
			achado = mensagem if int(mensagem.get("linha", -1)) >= 0 else {}
			busca.mostrar_resultado(mensagem)
			queue_redraw()
		"trecho":
			if _copia_pendente.size() == 2:
				var texto := GradeTerminal.texto_do_trecho(mensagem.get("linhas", []), int(mensagem.get("de", 0)),
					_copia_pendente[0], _copia_pendente[1])
				_copia_pendente = []
				_para_area_de_transferencia(texto)
		"sessao_encerrada":
			sessao = 0
			_reiniciando = false
			sessao_encerrada.emit(int(mensagem.get("codigo", 0)))


func _nova_grade(mensagem: Dictionary) -> void:
	var anterior: Array = grade.get("conteudo", [])
	grade = mensagem
	_atualizar_linhas(anterior)
	var rolagem = grade.get("rolagem", {})
	var total := int(rolagem.get("total", 0)) if rolagem is Dictionary else 0
	if GradeTerminal.no_fim(grade):
		nova_saida = false
	elif total > _total_visto and _total_visto > 0:
		nova_saida = true
	_total_visto = total
	if modo.ativo:
		modo.atualizar(grade)
	queue_redraw()


func _para_area_de_transferencia(texto: String) -> void:
	if not texto.is_empty():
		DisplayServer.clipboard_set(texto)


func _ao_desconectar(motivo: String) -> void:
	falha.emit(motivo)


func _ao_falhar(motivo: String) -> void:
	_abrindo = false
	if not cliente.conectado():
		sessao = 0
	_falhou = sessao == 0
	_mostrar_aviso(motivo)


func _mostrar_aviso(motivo: String) -> void:
	_aviso = motivo
	queue_redraw()


func _ao_redimensionar() -> void:
	if busca != null and busca.visible:
		busca.alinhar(size.x)
	var t := tamanho_em_celulas()
	if cliente != null and sessao > 0 and t != _tamanho_enviado:
		_tamanho_enviado = t
		cliente.enviar(ProtocoloLabd.redimensionar(sessao, t.x, t.y))
	_encaixar_linhas()
	queue_redraw()


func _ao_fechar_busca() -> void:
	achado = {}
	if is_inside_tree():
		grab_focus()
	_ao_redimensionar()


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
	if not tecla.pressed:
		return
	if referencia_visivel:
		referencia_visivel = false # qualquer tecla fecha a referência e não vai ao programa
		_encaixar_linhas()
		queue_redraw()
		accept_event()
		return
	if modo.ativo:
		_tecla_do_modo(tecla)
		accept_event()
		return
	if _atalho(AtalhosTerminal.acao(tecla, _tem_selecao, _tem_historico())):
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


## Há linhas acima da tela? Na tela alternativa (Vim, Less) não há: as teclas de rolagem com
## Shift vão ao programa.
func _tem_historico() -> bool:
	var rolagem = grade.get("rolagem", {})
	return not _tela_alternativa() and rolagem is Dictionary and not rolagem.is_empty() and int(rolagem["total"]) > int(rolagem["visivel"])


func _tela_alternativa() -> bool:
	return grade.get("alternativa", false) == true


func _rolar_roda(direcao: int) -> void:
	if not _tela_alternativa():
		cliente.enviar(ProtocoloLabd.rolar(sessao, direcao * LINHAS_POR_RODA))
		return
	var tecla := InputEventKey.new()
	tecla.pressed = true
	tecla.keycode = KEY_UP if direcao < 0 else KEY_DOWN
	var pedido := ProtocoloLabd.teclar(sessao, tecla)
	for _linha in LINHAS_POR_RODA:
		cliente.enviar(pedido)


## Executa um atalho do terminal. Devolve false se não era atalho.
func _atalho(acao: String) -> bool:
	match acao:
		"":
			return false
		AtalhosTerminal.COPIAR:
			copiar()
		AtalhosTerminal.COLAR:
			colar()
		AtalhosTerminal.BUSCAR:
			abrir_busca()
		AtalhosTerminal.SELECIONAR:
			_entrar_no_modo()
		AtalhosTerminal.REFERENCIA:
			referencia_visivel = true
			_encaixar_linhas()
			queue_redraw()
		AtalhosTerminal.PURISTA:
			pediu_purista.emit()
		AtalhosTerminal.FIM:
			cliente.enviar(ProtocoloLabd.rolar_ao_fim(sessao))
		AtalhosTerminal.AUMENTAR, AtalhosTerminal.DIMINUIR, AtalhosTerminal.LETRA_NORMAL:
			mudar_fonte(AtalhosTerminal.tamanho_fonte(tamanho_fonte, acao))
		_:
			cliente.enviar(ProtocoloLabd.rolar(sessao, AtalhosTerminal.linhas_da_rolagem(acao, int(grade.get("linhas", 24)))))
	return true


func _entrar_no_modo() -> void:
	limpar_selecao()
	modo.entrar(grade)
	queue_redraw()


func _tecla_do_modo(tecla: InputEventKey) -> void:
	var efeito := modo.tecla(tecla)
	if efeito.has("rolar"):
		cliente.enviar(ProtocoloLabd.rolar(sessao, int(efeito["rolar"])))
	if efeito.has("copiar"):
		copiar_intervalo(efeito["copiar"][0], efeito["copiar"][1])
	queue_redraw()


func _ao_clicar(botao: InputEventMouseButton) -> void:
	if not botao.pressed and botao.button_index != MOUSE_BUTTON_LEFT:
		return
	match botao.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			_rolar_roda(-1)
		MOUSE_BUTTON_WHEEL_DOWN:
			_rolar_roda(1)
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
	var dentro := ponto - _origem_grade()
	var coluna := clampi(int(dentro.x / _celula.x), 0, colunas - 1)
	var linha := clampi(int(dentro.y / _celula.y), 0, linhas - 1)
	return Vector2i(coluna, GradeTerminal.deslocamento(grade) + linha)


## O cursor só pisca (e só pede redesenho) com foco e se o jogador quiser.
func _process(delta: float) -> void:
	if _contraste_desenhado != alto_contraste:
		_contraste_desenhado = alto_contraste
		_fundo.queue_redraw()
		_atualizar_linhas([])
		queue_redraw()
	if not cursor_pisca or not has_focus():
		if not _cursor_aceso:
			_cursor_aceso = true
			queue_redraw()
		return
	_tempo += delta
	if _tempo >= PISCAR_SEGUNDOS:
		_tempo = 0.0
		_cursor_aceso = not _cursor_aceso
		queue_redraw()


func _desenhar_fundo() -> void:
	_fundo.draw_rect(Rect2(Vector2.ZERO, size), tema()["fundo"])


## Cada linha conserva os próprios comandos de desenho. Cursor, seleção e avisos ficam na frente.
func _atualizar_linhas(anterior: Array) -> void:
	var conteudo: Array = grade.get("conteudo", [])
	while _linhas_renderizadas.size() > conteudo.size():
		var excedente: Node2D = _linhas_renderizadas.pop_back()
		excedente.hide()
		excedente.queue_free()
	for i in conteudo.size():
		if i == _linhas_renderizadas.size():
			var nova := Node2D.new()
			nova.show_behind_parent = true
			nova.draw.connect(_desenhar_linha.bind(nova, i))
			add_child(nova)
			_linhas_renderizadas.append(nova)
		if i >= anterior.size() or anterior[i] != conteudo[i]:
			_linhas_renderizadas[i].queue_redraw()
	_encaixar_linhas()


func _encaixar_linhas() -> void:
	var origem := _origem_grade()
	var cabem := tamanho_em_celulas().y
	for i in _linhas_renderizadas.size():
		var linha := _linhas_renderizadas[i]
		linha.position = origem + Vector2(0, i * _celula.y)
		linha.visible = not referencia_visivel and i < cabem


func _desenhar_linha(alvo: Node2D, indice: int) -> void:
	var cores := tema()
	var conteudo: Array = grade.get("conteudo", [])
	if indice >= conteudo.size():
		return
	for trecho in conteudo[indice]:
		_desenhar_trecho(alvo, trecho, cores)


func _draw() -> void:
	var cores := tema()
	if referencia_visivel:
		_desenhar_referencia(cores)
		return
	draw_set_transform(_origem_grade())
	_desenhar_achado(cores)
	_desenhar_selecao(cores)
	if modo.ativo:
		_desenhar_modo(cores)
	else:
		_desenhar_cursor(cores)
	draw_set_transform(Vector2.ZERO)
	_desenhar_barra(cores)
	_desenhar_avisos(cores)


func _desenhar_trecho(alvo: CanvasItem, trecho: Dictionary, cores: Dictionary) -> void:
	var estilo := int(trecho.get("e", 0))
	var frente := ProtocoloLabd.cor(trecho.get("f"), cores["texto"])
	var fundo := ProtocoloLabd.cor(trecho.get("b"), cores["fundo"])
	if estilo & INVERSO:
		var troca := frente
		frente = fundo
		fundo = troca
	var largura := int(trecho.get("l", 1))
	var texto := str(trecho.get("t", ""))
	var origem := Vector2(int(trecho.get("c", 0)) * _celula.x, 0)
	var extensao := Vector2(texto.length() * largura * _celula.x, _celula.y)
	if fundo != cores["fundo"]:
		alvo.draw_rect(Rect2(origem, extensao), fundo)
	var fonte := _fonte_negrito if estilo & NEGRITO else _fonte
	if largura == 1 and _avanco_exato and _so_ascii(texto):
		alvo.draw_string(fonte, origem + Vector2(0, _ascendente), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte, frente)
	else:
		for i in texto.length():
			var posicao := origem + Vector2(i * largura * _celula.x, _ascendente)
			alvo.draw_string(fonte, posicao, texto[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte, frente)
	if estilo & SUBLINHADO:
		var y := origem.y + _celula.y - 1
		alvo.draw_line(Vector2(origem.x, y), Vector2(origem.x + extensao.x, y), frente)


static func _so_ascii(texto: String) -> bool:
	for i in texto.length():
		if texto.unicode_at(i) > 126:
			return false
	return true


func _desenhar_cursor(cores: Dictionary) -> void:
	var cursor: Dictionary = grade.get("cursor", {})
	if cursor.is_empty() or not cursor.get("visivel", false):
		return
	var origem := Vector2(int(cursor["coluna"]) * _celula.x, int(cursor["linha"]) * _celula.y)
	var cor: Color = cores["cursor"]
	if not has_focus():
		draw_rect(Rect2(origem, _celula), Color(cor, 0.6), false, 1.0) # sem foco: só o contorno
		return
	if not _cursor_aceso:
		return
	match estilo_cursor:
		"barra":
			draw_rect(Rect2(origem, Vector2(2, _celula.y)), cor)
		"sublinhado":
			draw_rect(Rect2(origem + Vector2(0, _celula.y - 2), Vector2(_celula.x, 2)), cor)
		_:
			draw_rect(Rect2(origem, _celula), Color(cor, 0.7))


func _desenhar_modo(cores: Dictionary) -> void:
	var topo := GradeTerminal.deslocamento(grade)
	if modo.marcando:
		var pontas := modo.pontas()
		_desenhar_intervalo(pontas[0], pontas[1], cores["selecao"])
	var origem := Vector2(modo.cursor.x * _celula.x, (modo.cursor.y - topo) * _celula.y)
	draw_rect(Rect2(origem, _celula), cores["destaque"])
	draw_rect(Rect2(origem, _celula), cores["cursor"], false, 1.0)


func _desenhar_achado(cores: Dictionary) -> void:
	if achado.is_empty():
		return
	var linha := int(achado["linha"]) - GradeTerminal.deslocamento(grade)
	if linha < 0 or linha >= grade.get("conteudo", []).size():
		return
	var origem := Vector2(int(achado["coluna"]) * _celula.x, linha * _celula.y)
	draw_rect(Rect2(origem, Vector2(int(achado["comprimento"]) * _celula.x, _celula.y)), cores["destaque"])


func _desenhar_selecao(cores: Dictionary) -> void:
	if _tem_selecao:
		_desenhar_intervalo(_sel_inicio, _sel_fim, cores["selecao"])


## Pinta as células entre duas posições (coluna, linha no histórico) que estão na tela.
func _desenhar_intervalo(a: Vector2i, b: Vector2i, cor: Color) -> void:
	var pontas := GradeTerminal.ordenar(a, b)
	var colunas := int(grade.get("colunas", 0))
	var topo := GradeTerminal.deslocamento(grade)
	var visiveis: int = grade.get("conteudo", []).size()
	for absoluta in range(maxi(pontas[0].y, topo), mini(pontas[1].y, topo + visiveis - 1) + 1):
		var de := pontas[0].x if absoluta == pontas[0].y else 0
		var ate := pontas[1].x if absoluta == pontas[1].y else colunas - 1
		var origem := Vector2(de * _celula.x, (absoluta - topo) * _celula.y)
		draw_rect(Rect2(origem, Vector2((ate - de + 1) * _celula.x, _celula.y)), cor)


## Barra fina à direita enquanto a vista está no histórico: mostra onde se está.
func _desenhar_barra(cores: Dictionary) -> void:
	if GradeTerminal.no_fim(grade):
		return
	var rolagem: Dictionary = grade["rolagem"]
	var total := maxf(1.0, float(rolagem["total"]))
	var topo := _origem_grade().y
	var altura_grade := size.y - topo - ALTURA_STATUS
	var altura := maxf(_celula.y, altura_grade * float(rolagem["visivel"]) / total)
	var y := topo + (altura_grade - altura) * float(rolagem["deslocamento"]) / maxf(1.0, total - float(rolagem["visivel"]))
	draw_rect(Rect2(size.x - 4, y, 3, altura), Color(cores["cursor"], 0.5))


## Avisos do emulador, sempre fora da saída do shell: uma faixa embaixo, com fundo próprio.
func _desenhar_avisos(cores: Dictionary) -> void:
	var etiqueta := ""
	if not _aviso.is_empty():
		etiqueta = "labd: " + _aviso
	elif modo.ativo:
		etiqueta = CatalogoIdiomas.localizar("SELEÇÃO  setas/hjkl movem · v marca · y copia · Esc sai")
	elif nova_saida:
		etiqueta = CatalogoIdiomas.localizar("↓ nova saída abaixo · Shift+End volta ao fim")
	elif not GradeTerminal.no_fim(grade):
		etiqueta = CatalogoIdiomas.localizar("histórico · Shift+End volta ao fim")
	if not etiqueta.is_empty():
		var topo := size.y - ALTURA_STATUS
		draw_rect(Rect2(0, topo, size.x, ALTURA_STATUS), cores["fundo"])
		draw_multiline_string(_fonte, Vector2(4, topo + _fonte.get_ascent(8)), etiqueta,
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, 8, 2, COR_AVISO if not _aviso.is_empty() else cores["cursor"])


func _desenhar_referencia(cores: Dictionary) -> void:
	var itens: Array = AtalhosTerminal.referencia()
	# Cabe na altura do terminal acoplado: a letra encolhe antes de a lista sair da caixa.
	var tamanho := clampi(int((size.y - 16.0) / (itens.size() + 1) / 1.3), 7, maxi(7, tamanho_fonte - 1))
	var altura_linha := _fonte.get_height(tamanho) + 1.0
	var caixa := Rect2(Vector2(4, 4), Vector2(size.x - 8.0, minf(size.y - 8.0, (itens.size() + 1) * altura_linha + 10.0)))
	draw_rect(caixa, cores["fundo"])
	draw_rect(caixa, cores["cursor"], false, 1.0)
	var y := caixa.position.y + 4.0 + _fonte.get_ascent(tamanho)
	draw_string(_fonte_negrito, Vector2(caixa.position.x + 8, y), CatalogoIdiomas.localizar("Atalhos do terminal (qualquer tecla fecha)"),
		HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho, cores["cursor"])
	var coluna := caixa.position.x + minf(caixa.size.x * 0.42, 230.0)
	for item in itens:
		y += altura_linha
		draw_string(_fonte_negrito, Vector2(caixa.position.x + 8, y), item[0], HORIZONTAL_ALIGNMENT_LEFT, coluna - caixa.position.x - 12, tamanho, cores["texto"])
		draw_string(_fonte, Vector2(coluna, y), item[1], HORIZONTAL_ALIGNMENT_LEFT, caixa.end.x - coluna - 8, tamanho, cores["texto"])
