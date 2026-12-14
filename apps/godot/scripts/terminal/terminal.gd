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

const TEMAS := RenderTerminal.TEMAS
const COR_AVISO := RenderTerminal.COR_AVISO
const LINHAS_POR_RODA := 3
const NEGRITO := RenderTerminal.NEGRITO
const SUBLINHADO := RenderTerminal.SUBLINHADO
const INVERSO := RenderTerminal.INVERSO
const PISCAR_SEGUNDOS := 0.5
## Respiro entre a borda e o texto.
const MARGEM := RenderTerminal.MARGEM
const ALTURA_STATUS := RenderTerminal.ALTURA_STATUS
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
var _render := RenderTerminal.new()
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
	if tamanho_fonte <= 0:
		tamanho_fonte = fonte_escolhida
	_render.medir(tamanho_fonte)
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
	return Vector2i(maxi(10, int(util.x / _render.celula.x)), maxi(2, int(util.y / _render.celula.y)))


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
	_render.medir(tamanho_fonte)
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
	grade = GradeTerminal.aplicar(grade, mensagem)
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
	var coluna := clampi(int(dentro.x / _render.celula.x), 0, colunas - 1)
	var linha := clampi(int(dentro.y / _render.celula.y), 0, linhas - 1)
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
		linha.position = origem + Vector2(0, i * _render.celula.y)
		linha.visible = not referencia_visivel and i < cabem


func _desenhar_linha(alvo: Node2D, indice: int) -> void:
	_render.desenhar_linha(alvo, grade, indice, tema())


func _draw() -> void:
	var cores := tema()
	if referencia_visivel:
		_render.desenhar_referencia(self, size, cores)
		return
	var origem := _origem_grade()
	draw_set_transform(origem)
	_render.desenhar_achado(self, grade, achado, cores)
	if _tem_selecao:
		_render.desenhar_intervalo(self, grade, _sel_inicio, _sel_fim, cores["selecao"])
	if modo.ativo:
		_render.desenhar_modo(self, grade, modo, cores)
	else:
		_render.desenhar_cursor(self, grade, estilo_cursor, cores, {"foco": has_focus(), "aceso": _cursor_aceso})
	draw_set_transform(Vector2.ZERO)
	_render.desenhar_barra(self, grade, origem.y, size, cores)
	var etiqueta := RenderTerminal.texto_aviso(grade, _aviso, modo.ativo, nova_saida)
	_render.desenhar_avisos(self, size, etiqueta, not _aviso.is_empty(), cores)
