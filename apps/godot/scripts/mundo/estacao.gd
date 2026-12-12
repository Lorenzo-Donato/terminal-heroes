class_name Estacao
extends Node2D
## A estação polar (M3 e M4): mapa gerado pelo GeradorMapa, desenhado com o GerenciadorTiles
## (paredes e água colidem), objetos do PixelLab e os pinguins. O jogador anda em 8 direções, a
## câmera o segue presa ao mapa. A entrada abriga o CRT da campanha. No laboratório, Aurora
## apresenta uma missão paralela com duas bancadas e o rádio informa o estado da estação.
##
## O RoteadorEntrada decide o contexto (exploração, diálogo, terminal acoplado ou em tela cheia,
## pausa). Cada PC mantém seu terminal e as sessões compartilham a conexão com o labd. O jogo
## envia missão e identidade física. O labd resolve a conta e devolve o contexto do painel.
##
## Campanha: o CRT abre a próxima missão (Campanha), o pinguim da estação apresenta cada uma e,
## com o terminal aberto, dá dicas progressivas. M5: a última missão é a Permission Gate. Depois de cada comando o jogo pede ao labd que confira
## os objetivos no laboratório (o labd confere de fora, pelo acesso efetivo). Quando a missão fica
## completa, o portão do servidor abre, a luz do painel fica verde, o pinguim da estação comemora e
## o progresso é salvo. Na pausa, R reinicia a missão: laboratório, portão e progresso voltam ao início.

const ALCANCE := 40.0 # dos pés do jogador até o centro da célula do objeto

const COR_TELA := Color("#0c1612")
const COR_FOSFORO := Color("#85c78a")
const TELA := Vector2(640, 360) # tamanho mínimo; numa janela de outra proporção sobra mais estação
## Fração de baixo da tela que o terminal acoplado ocupa.
const ACOPLADO := 0.58
const INTERFACE_TERMINAL := preload("res://cenas/estacao/interface_terminal.tscn")
const CENA_TERMINAL := preload("res://cenas/terminal.tscn")
## No modo purista, F1 mostra o painel (com a dica) por este tempo, por cima do terminal.
const ESPIAR_SEGUNDOS := 10.0
## Espera depois de um Enter antes de conferir os objetivos (o comando precisa terminar).
const ESPERA_VALIDAR := 0.7

const REVISAO := Campanha.REVISAO
const BANCADAS_REVISAO := ["pc-edicao", "pc-revisao"]
const TITULO_REVISAO := Campanha.TITULO_REVISAO


## Semente do mapa: a mesma semente, a mesma estação.
@export var semente := 7
## O terminal inicia o labd ao abrir (desligado nos testes, que não têm labd).
@export var conectar_terminal := true
## O teclado move o jogador na exploração (desligado nos testes, que escrevem em jogador.entrada).
@export var teclado_move_jogador := true
## Onde o progresso fica salvo (os testes usam um arquivo próprio).
@export var arquivo_progresso := Progresso.ARQUIVO_PADRAO
## Onde as preferências ficam (o modo purista e a letra mudam pelo teclado, dentro do jogo).
@export var arquivo_configuracoes := Configuracoes.ARQUIVO_PADRAO

var mapa: Mapa
var tiles: GerenciadorTiles
var terreno: TileMapLayer
var jogador: Pinguim
var npc: Pinguim
var aurora: Pinguim
var _aurora_brain := AuroraBrain.new()
## Coisas com que se interage: nome, ponto (centro da célula) e dica.
var interativos: Array[Dictionary] = []
var roteador := RoteadorEntrada.new()
class Bancada:
	var terminal: TerminalVivo
	var contexto: Dictionary = {}
	var estudo: ContextoPedagogico
	var validar_em := -1.0

var _bancadas: Dictionary[String, Bancada] = {}
var _estudos: Dictionary[String, ContextoPedagogico] = {}
var _bancada: Bancada
## O terminal selecionado. As demais bancadas continuam com suas sessões no mesmo labd.
var terminal: TerminalVivo:
	get:
		return _bancada.terminal if _bancada != null else null
var _cliente_labd: ClienteLabd
var _radio := RadioEstacao.new()
var objetivo: PainelPedagogico
var _dica: Label
var _caixa: PanelContainer
var _fala: Label
var _camada_terminal: CanvasLayer
var _moldura: Panel
var _dica_terminal: Label
var _pausa: Control
var progresso: Progresso
## A porta do servidor está aberta (a Permission Gate foi concluída).
var porta_aberta := false
var clima: Clima
## O que o pinguim da estação diz na próxima conversa, deixado por um evento de missão.
var _fala_pendente := ""
## Modo purista: F1 mostrou o painel por cima do terminal por alguns segundos.
var _tempo_dica: Timer
var _reiniciando := ""
var _comemorar: Aviso


func _ready() -> void:
	Controles.registrar()
	process_mode = Node.PROCESS_MODE_ALWAYS # a estação trata a pausa; o mundo dentro dela para
	y_sort_enabled = true
	tiles = GerenciadorTiles.carregar()
	mapa = GeradorMapa.gerar(semente)
	_desenhar_terreno()
	_radio.evento.connect(_ao_evento)
	add_child(_radio)
	for info in mapa.objetos:
		var o := Objeto.criar(info)
		o.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(o)
		if info["interacao"] == "radio":
			_radio.instalar(o)
	npc = _criar_pinguim("peng-npc", centro(mapa.npc), 0)
	if mapa.aurora != Vector2i.ZERO:
		aurora = _criar_pinguim("peng-002", centro(mapa.aurora), 0)
		interativos.append({"nome": "aurora", "ponto": aurora.position, "dica": _dica_interacao("aurora")})
	jogador = _criar_pinguim("peng-000", centro(mapa.inicio), 4)
	jogador.controlado = teclado_move_jogador
	_criar_camera()
	interativos.append({"nome": "npc", "ponto": npc.position, "dica": _dica_interacao("npc")})
	for info in mapa.objetos:
		if info["interacao"] not in ["", AuroraBrain.COMPUTADOR]:
			interativos.append({"nome": info["interacao"], "ponto": centro(info["celula"]), "dica": _dica_interacao(info["interacao"])})
	_criar_interface()
	_criar_camada_terminal()
	clima = Clima.new()
	add_child(clima)
	progresso = Progresso.carregar(arquivo_progresso)
	if not progresso.salvar(): # fixa a identidade antes de qualquer contato com o Linux
		conectar_terminal = false
		_comemorar.avisar(Configuracoes.localizar("Não foi possível gravar o save. Laboratório indisponível."))
	aplicar_mundo(false)
	roteador.mudou.connect(_ao_mudar_contexto)
	get_viewport().size_changed.connect(_ao_redimensionar_tela)
	_ao_redimensionar_tela()
	_cliente_labd = ClienteLabd.new()
	_cliente_labd.campanha = progresso.campanha
	_cliente_labd.progresso_da_campanha = progresso
	_cliente_labd.mensagem_recebida.connect(_ao_receber_labd)
	_cliente_labd.desconectado.connect(func(_motivo: String) -> void: _finalizar_reinicio())
	add_child(_cliente_labd)
	_aurora_brain.pinguim = aurora
	_aurora_brain.cliente = _cliente_labd
	_aurora_brain.missao = REVISAO
	_aurora_brain.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_aurora_brain)
	_radio.observador.conectar(_cliente_labd, progresso.completa(ObservadorRadio.MISSAO))
	if conectar_terminal:
		_aquecer_labd.call_deferred()


func _aquecer_labd() -> void:
	if not _cliente_labd.conectado():
		_cliente_labd.iniciar()


static func _dica_interacao(nome: String) -> String:
	return Configuracoes.localizar("", "estacao", "dica." + nome)


## A área visível em pixels do jogo: 640x360 em 16:9, mais larga ou mais alta em outras janelas.
func tela() -> Vector2:
	return get_viewport().get_visible_rect().size


func _ao_redimensionar_tela() -> void:
	var t := tela()
	_dica.position = Vector2(8, t.y - 20)
	_caixa.custom_minimum_size = Vector2(minf(560.0, t.x - 80.0), 0)
	_caixa.size = Vector2(_caixa.custom_minimum_size.x, 0)
	_caixa.position = Vector2(roundf((t.x - _caixa.custom_minimum_size.x) / 2.0), t.y - 80)
	_pausa.size = t
	_comemorar.position = Vector2(40, 40)
	_comemorar.size = Vector2(t.x - 80, 48)
	clima.ajustar(t)
	_ao_mudar_contexto(roteador.atual, roteador.atual)


## Centro de uma célula em pixels (os pés de quem está nela).
static func centro(celula: Vector2i) -> Vector2:
	return Vector2(celula) * GerenciadorTiles.PECA + Vector2.ONE * (GerenciadorTiles.PECA / 2.0)


func celula_de(ponto: Vector2) -> Vector2i:
	return Vector2i((ponto / GerenciadorTiles.PECA).floor())


func _desenhar_terreno() -> void:
	terreno = TileMapLayer.new()
	terreno.name = "Terreno"
	terreno.tile_set = tiles.tileset
	terreno.z_index = -10 # sempre embaixo dos objetos e pinguins, que se ordenam por Y
	add_child(terreno)
	for y in mapa.altura:
		for x in mapa.largura:
			var c := Vector2i(x, y)
			var bioma := mapa.bioma(c)
			var alto := mapa.e_alto(c)
			var m := 0
			if alto:
				var tipo_alto := tiles.tipo(bioma, true)
				m = GerenciadorTiles.mascara(func(dx: int, dy: int) -> bool: return _liga(c + Vector2i(dx, dy), tipo_alto))
			terreno.set_cell(c, tiles.fonte(bioma), tiles.peca(bioma, alto, m, c))


## Um vizinho liga com uma célula alta quando também é alto do mesmo tipo (parede com parede,
## água com água), mesmo sendo de outro tileset. Fora do mapa conta como ligado.
func _liga(c: Vector2i, tipo_alto: String) -> bool:
	if not mapa.dentro(c):
		return true
	return mapa.e_alto(c) and tiles.tipo(mapa.bioma(c), true) == tipo_alto


func _process(delta: float) -> void:
	for bancada in _bancadas.values():
		if bancada.validar_em >= 0.0:
			bancada.validar_em -= delta
			if bancada.validar_em < 0.0 and bancada.terminal.missao != _reiniciando:
				bancada.terminal.validar()
	var alvo := interativo_perto()
	var explorando := roteador.atual == RoteadorEntrada.Contexto.EXPLORACAO
	_dica.text = str(alvo["dica"]) if explorando and not alvo.is_empty() else ""
	if _caixa.visible and alvo.is_empty():
		fechar_fala()


## Antes da interface: assim F10, F11 e F12 chegam aqui mesmo com o terminal focado. Tudo o que o
## roteador não reconhece segue adiante (para o terminal, nos contextos de terminal).
func _input(evento: InputEvent) -> void:
	var acao := roteador.acao(evento)
	if acao.is_empty():
		return
	get_viewport().set_input_as_handled()
	match acao:
		"interagir":
			interagir()
		"fechar":
			fechar_fala()
		"pausar":
			roteador.pausar()
		"retomar":
			roteador.retomar()
		"reiniciar":
			roteador.retomar()
			reiniciar_missao()
		"terminal_alternar":
			alternar_terminal()
		"terminal_sair":
			sair_do_terminal()
		"dica":
			mostrar_dica()
		"proxima_atividade":
			abrir_proxima_atividade()
		"primeiros_passos":
			alternar_primeiros_passos()
		"painel_acima", "painel_abaixo":
			objetivo.rolar(-1 if acao == "painel_acima" else 1)
		"menu":
			voltar_ao_menu()


func _ao_mudar_contexto(_anterior: RoteadorEntrada.Contexto, atual: RoteadorEntrada.Contexto) -> void:
	jogador.controlado = teclado_move_jogador and roteador.movimento_livre()
	if not roteador.movimento_livre():
		jogador.entrada = Vector2.ZERO
	get_tree().paused = atual == RoteadorEntrada.Contexto.PAUSA
	_pausa.visible = atual == RoteadorEntrada.Contexto.PAUSA
	var no_terminal := roteador.no_terminal()
	objetivo.proxima.disabled = not no_terminal
	objetivo.passos.disabled = not no_terminal
	if terminal != null:
		if no_terminal and not terminal.visible:
			terminal.mostrar()
		elif not no_terminal and terminal.visible and atual != RoteadorEntrada.Contexto.PAUSA:
			terminal.ocultar()
	_moldura.visible = no_terminal or (atual == RoteadorEntrada.Contexto.PAUSA and terminal != null and terminal.visible)
	_posicionar_terminal(atual == RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA)
	# Acoplado, a câmera desce para o pinguim ficar no meio da faixa da estação que sobra em cima.
	var camera: Camera2D = jogador.get_node("Camera")
	var acoplado := atual == RoteadorEntrada.Contexto.TERMINAL_ACOPLADO or (
		atual == RoteadorEntrada.Contexto.PAUSA and terminal != null and terminal.visible and _moldura.position.y > 0)
	camera.offset = Vector2(0, roundf(tela().y * ACOPLADO / 2.0)) if acoplado else Vector2.ZERO
	var painel_no_terminal := no_terminal and (not TerminalVivo.purista or not _tempo_dica.is_stopped())
	objetivo.visible = not objetivo.titulo.text.is_empty() and (atual == RoteadorEntrada.Contexto.EXPLORACAO or painel_no_terminal)
	_dica_terminal.visible = not TerminalVivo.purista
	_dica_terminal.text = Controles.rotulo_funcoes() + Configuracoes.localizar("  dica · estação · tela cheia · pausa  |  Ctrl+Shift+H atalhos")


## O interativo mais perto dos pés do jogador, dentro do alcance, ou {}.
func interativo_perto() -> Dictionary:
	var pontos := interativos.map(func(i: Dictionary) -> Vector2:
		return aurora.position if i["nome"] == "aurora" else i["ponto"])
	var indice := mais_proximo(jogador.position, pontos, ALCANCE)
	return {} if indice < 0 else interativos[indice]


## Índice do ponto mais perto de `origem` a no máximo `alcance`, ou -1.
static func mais_proximo(origem: Vector2, pontos: Array, alcance: float) -> int:
	var melhor := -1
	var menor := alcance
	for i in pontos.size():
		var distancia := origem.distance_to(pontos[i])
		if distancia <= menor:
			melhor = i
			menor = distancia
	return melhor


## Faz o que o objeto perto faz. Devolve o nome do objeto, ou "" se não havia nenhum.
func interagir() -> String:
	if _caixa.visible:
		fechar_fala()
		return ""
	var alvo := interativo_perto()
	if alvo.is_empty():
		return ""
	var nome: String = alvo["nome"]
	if nome == "crt":
		abrir_terminal(missao_atual())
		return nome
	if BANCADAS_REVISAO.has(nome):
		abrir_terminal(REVISAO, nome)
		return nome
	match nome:
		"npc":
			npc.direcao = Pinguins.direcao_de(jogador.position - npc.position)
			_fala.text = fala_do_npc()
		"aurora":
			aurora.direcao = Pinguins.direcao_de(jogador.position - aurora.position)
			_fala.text = _aurora_brain.fala(progresso.completa(REVISAO))
			if conectar_terminal and not progresso.completa(REVISAO):
				_aurora_brain.iniciar(mapa)
		"radio":
			_fala.text = _radio.consultar()
			if progresso.completa(ObservadorRadio.MISSAO):
				_fala.text += "\n" + GuiaRadio.conclusao()
			elif missao_atual() == ObservadorRadio.MISSAO:
				_fala.text += "\n" + GuiaRadio.briefing()
		_:
			_fala.text = Configuracoes.localizar("", "estacao", ("aberta." if porta_aberta else "fala.") + nome)
	_caixa.show()
	roteador.ir(RoteadorEntrada.Contexto.DIALOGO)
	return nome


## A missão que o CRT abre agora: a primeira da campanha ainda não concluída.
func missao_atual() -> String:
	return Campanha.proxima(progresso)


## O pinguim da estação: apresenta a missão; com o terminal dela aberto, dá a próxima dica.
func fala_do_npc() -> String:
	if not _fala_pendente.is_empty():
		var fala := _fala_pendente
		_fala_pendente = ""
		return fala
	if Campanha.concluidas(progresso) == Campanha.MISSOES.size():
		return Configuracoes.localizar("", "estacao", "fim")
	var missao := missao_atual()
	var estudo := _estudo(missao)
	var dica := estudo.proxima_dica()
	if not dica.is_empty():
		return dica
	return estudo.introducao()


func _estudo(missao: String) -> ContextoPedagogico:
	if not _estudos.has(missao):
		_estudos[missao] = ContextoPedagogico.new(missao)
	return _estudos[missao]


## F1 mostra a próxima dica da bancada em uso.
func mostrar_dica() -> void:
	if _bancada == null:
		return
	_bancada.estudo.proxima_dica()
	if TerminalVivo.purista:
		_tempo_dica.start(ESPIAR_SEGUNDOS)
	_atualizar_painel()


func alternar_primeiros_passos() -> void:
	if terminal == null or terminal.missao != Campanha.MISSOES[0]:
		return
	var estudo := _bancada.estudo
	estudo.primeiros_passos = not estudo.primeiros_passos
	if TerminalVivo.purista:
		_tempo_dica.start(ESPIAR_SEGUNDOS)
	_atualizar_painel()
	objetivo.leitura.scroll_vertical = 0


func proxima_atividade() -> String:
	return Campanha.seguinte(progresso, terminal.missao) if terminal != null and terminal.identidade == "crt" else ""


func abrir_proxima_atividade() -> void:
	var proxima := proxima_atividade()
	if proxima.is_empty() or not roteador.no_terminal():
		return
	var tela_cheia := roteador.atual == RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA
	abrir_terminal(proxima)
	if tela_cheia:
		roteador.ir(RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA)


## Ctrl+Shift+P no terminal: só o terminal, sem painel nem linha de atalhos (ou de volta). Os
## objetivos continuam a um F1 de distância. A escolha fica salva.
func alternar_purista() -> void:
	TerminalVivo.purista = not TerminalVivo.purista
	_tempo_dica.stop()
	Configuracoes.guardar_purista(TerminalVivo.purista, arquivo_configuracoes)
	_ao_mudar_contexto(roteador.atual, roteador.atual)


func fechar_fala() -> void:
	_caixa.hide()
	if roteador.atual == RoteadorEntrada.Contexto.DIALOGO:
		roteador.ir(RoteadorEntrada.Contexto.EXPLORACAO)


## Abre a bancada, ou volta ao PTY e ao histórico que ela já tem.
func abrir_terminal(missao: String, identidade := "crt") -> void:
	if missao == _reiniciando:
		return
	if progresso.reinicios_pendentes.has(missao):
		_enviar_reinicio(missao)
		_comemorar.avisar(Configuracoes.localizar("Concluindo o reset pendente. Tente abrir a bancada novamente."))
		return
	if _bancada != null:
		_bancada.estudo.rolagem = objetivo.leitura.scroll_vertical
	var bancada: Bancada = _bancadas.get(identidade)
	if bancada != null and bancada.terminal.missao != missao:
		_descartar_terminal(bancada)
		bancada = null
	if bancada == null:
		bancada = _criar_bancada(missao, identidade)
	if _bancada != bancada:
		if terminal != null and terminal.visible:
			terminal.ocultar()
		_bancada = bancada
		_tempo_dica.stop()
		_desenhar_painel()
		objetivo.leitura.set_deferred("scroll_vertical", bancada.estudo.rolagem)
	if not roteador.ir(RoteadorEntrada.Contexto.TERMINAL_ACOPLADO):
		_ao_mudar_contexto(roteador.atual, roteador.atual)


func _criar_bancada(missao: String, identidade: String) -> Bancada:
	var bancada := Bancada.new()
	bancada.estudo = _estudo(missao)
	var t: TerminalVivo = CENA_TERMINAL.instantiate()
	bancada.terminal = t
	_bancadas[identidade] = bancada
	t.missao = missao
	t.identidade = identidade
	t.cliente = _cliente_labd
	t.conectar_ao_abrir = conectar_terminal
	t.missao_aberta.connect(_ao_abrir_missao.bind(bancada))
	t.sessao_encerrada.connect(_ao_encerrar_sessao.bind(bancada))
	t.validacao.connect(_ao_validar.bind(bancada))
	t.comando_enviado.connect(func() -> void: bancada.validar_em = ESPERA_VALIDAR)
	t.pediu_purista.connect(alternar_purista)
	t.fonte_mudou.connect(func(tamanho: int) -> void: Configuracoes.guardar_fonte(tamanho, arquivo_configuracoes))
	t.hide()
	_moldura.add_child(t)
	if identidade == "crt":
		_radio.acompanhar(t)
	return bancada


func alternar_terminal() -> void:
	if roteador.atual == RoteadorEntrada.Contexto.TERMINAL_ACOPLADO:
		roteador.ir(RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA)
	elif roteador.atual == RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA:
		roteador.ir(RoteadorEntrada.Contexto.TERMINAL_ACOPLADO)


func sair_do_terminal() -> void:
	if roteador.no_terminal():
		roteador.ir(RoteadorEntrada.Contexto.EXPLORACAO)


## Cada resposta carrega o contexto ou a validação da bancada que a pediu.
func _ao_abrir_missao(contexto: Dictionary, bancada: Bancada) -> void:
	bancada.contexto = TraducoesMissao.aplicar(bancada.terminal.missao, contexto)
	bancada.contexto["missao"] = bancada.terminal.missao
	bancada.estudo.receber(bancada.contexto)
	if bancada == _bancada:
		_tempo_dica.stop()
		_atualizar_painel()
	if contexto.get("validavel", false):
		if bancada.terminal.missao == REVISAO:
			_aurora_brain.laboratorio_aberto()
		bancada.terminal.validar()


func _atualizar_painel() -> void:
	_desenhar_painel()
	_ao_mudar_contexto(roteador.atual, roteador.atual)


func _desenhar_painel() -> void:
	var estudo := _bancada.estudo
	var completa := progresso.completa(estudo.missao)
	var identidade := terminal.identidade if terminal != null else ""
	var orientacao := _aurora_brain.orientacao(identidade) if not identidade.is_empty() and estudo.missao == REVISAO and not completa else ""
	objetivo.apresentar(estudo, _bancada.contexto, completa, identidade, orientacao, not proxima_atividade().is_empty())


func _ao_validar(estado: Dictionary, bancada: Bancada) -> void:
	if bancada.terminal == null or bancada.contexto.is_empty():
		return
	var missao := bancada.terminal.missao
	if missao == _reiniciando or str(estado.get("missao", "")) != missao:
		return
	var objetivos: Array = bancada.contexto.get("objetivos", [])
	if not EstadoObjetivos.validacao_valida(estado, objetivos.size()):
		return
	var estudo := bancada.estudo
	var novos := estudo.objetivos.atualizar(estado["objetivos"], estado.get("observados", []))
	var ativo := _bancada != null and _bancada.estudo == estudo
	if ativo:
		if not novos.is_empty():
			_radio.sons.tocar(SonsEstacao.Efeito.OBJETIVO)
		for i in novos:
			_comemorar.avisar(estudo.registrar_objetivo(i))
			_ao_evento(EventosMissao.Evento.new(missao, EventosMissao.Gatilho.OBJETIVO_CONCLUIDO, i))
	if (missao == REVISAO or missao in Campanha.MISSOES) and not progresso.completa(missao):
		if estado["completa"]:
			estudo.dica = ""
			concluir_missao(missao)
		elif estado.get("checkpoint_pendente") == true:
			bancada.validar_em = maxf(bancada.validar_em, 1.0)
			_comemorar.destacar(Configuracoes.localizar("Guardando os arquivos da missão…"))
		elif estado.has("erro_checkpoint"):
			_comemorar.destacar(Configuracoes.localizar("Objetivos cumpridos. Falhou ao guardar os arquivos do laboratório. Confira o espaço e valide novamente."))
	if ativo:
		_atualizar_painel()


## Guarda a conquista e aplica os eventos da campanha quando for uma missão do CRT.
func concluir_missao(missao: String) -> void:
	if not progresso.marcar(missao, true):
		_comemorar.destacar(Configuracoes.localizar("Objetivos validados. Não foi possível gravar a conquista."))
		return
	var titulo := TraducoesMissao.titulo(missao, str(Campanha.TITULOS.get(missao, TITULO_REVISAO)))
	_comemorar.destacar(Configuracoes.localizar("★ Missão concluída: %s ★") % titulo)
	if missao == REVISAO:
		return
	npc.direcao = Pinguins.direcao_de(jogador.position - npc.position)
	_fala_pendente = ""
	_ao_evento(EventosMissao.Evento.new(missao, EventosMissao.Gatilho.MISSAO_CONCLUIDA))
	aplicar_mundo(true)


## Põe a estação no estado que o progresso pede: servidor aberto ou trancado, tempo limpo ou
## tempestade. Usado ao carregar, ao concluir e ao reiniciar uma missão.
func aplicar_mundo(animado: bool) -> void:
	var mundo := EventosMissao.estado(progresso)
	if mundo.servidor_aberto != porta_aberta:
		porta_aberta = mundo.servidor_aberto
		for o in _objetos_da_missao():
			if porta_aberta:
				o.abrir(animado)
			else:
				o.fechar()
	if mundo.clima != clima.atual:
		clima.definir(mundo.clima, animado)


## Estado persistente é reconstruído pelo progresso. Aqui entram apenas as reações do momento.
func _ao_evento(evento: EventosMissao.Evento) -> void:
	for acao in EventosMissao.acoes(evento):
		match acao.tipo:
			EventosMissao.TipoAcao.AVISO:
				_comemorar.avisar(acao.mensagem())
			EventosMissao.TipoAcao.FALA:
				_fala_pendente = acao.mensagem()
			EventosMissao.TipoAcao.AVISO_RADIO, EventosMissao.TipoAcao.FALA_RADIO:
				_radio.avisar(acao.mensagem())
				if acao.tipo == EventosMissao.TipoAcao.FALA_RADIO:
					_fala_pendente = acao.mensagem()
					npc.direcao = Pinguins.direcao_de(jogador.position - npc.position)


## Reinicia o laboratório da bancada selecionada e deixa os demais laboratórios abertos.
func reiniciar_missao() -> void:
	if not _reiniciando.is_empty():
		return
	var missao := terminal.missao if terminal != null else missao_atual()
	if terminal == null and _bancada != null and _bancada.contexto.get("missao") == REVISAO:
		missao = REVISAO
	if not conectar_terminal:
		_repor_progresso(missao)
		return
	if not progresso.solicitar_reinicio(missao):
		_comemorar.destacar(Configuracoes.localizar("Não foi possível registrar o reset no save."))
		return
	aplicar_mundo(false)
	_enviar_reinicio(missao)


func _enviar_reinicio(missao: String) -> void:
	if not _reiniciando.is_empty() or not conectar_terminal:
		return
	if not _cliente_labd.conectado() and not _cliente_labd.iniciar():
		return
	_reiniciando = missao
	if missao == ObservadorRadio.MISSAO:
		_radio.observador.preparando(true)
	if terminal != null and terminal.missao == missao and terminal.sessao > 0:
		terminal.reiniciar_missao()
	else:
		_cliente_labd.enviar(ProtocoloLabd.reiniciar(missao))


func _reconciliar_reinicios() -> void:
	if not progresso.reinicios_pendentes.is_empty():
		_enviar_reinicio(progresso.reinicios_pendentes[0])


func _ao_receber_labd(mensagem: Dictionary) -> void:
	if mensagem.get("tipo") == "ola":
		_reconciliar_reinicios()
		return
	if mensagem.get("tipo") == "falha_autosave":
		_comemorar.avisar(Configuracoes.localizar("Falhou ao guardar o trabalho. O jogo vai tentar novamente."))
		return
	if _reiniciando != REVISAO:
		var anterior := _aurora_brain.estado
		_aurora_brain.observar(mensagem)
		if anterior != _aurora_brain.estado and terminal != null and terminal.missao == REVISAO:
			_desenhar_painel()
	if _reiniciando.is_empty():
		return
	match mensagem.get("tipo", ""):
		"missao_reiniciada":
			if mensagem.get("missao", "") == _reiniciando:
				var confirmado := _repor_progresso(_reiniciando)
				_finalizar_reinicio()
				if confirmado:
					_reconciliar_reinicios()
		"erro":
			if not mensagem.has("terminal") and not mensagem.has("sessao"):
				_finalizar_reinicio()
				_comemorar.avisar(str(mensagem.get("motivo", "")))


func _finalizar_reinicio() -> void:
	if _reiniciando == ObservadorRadio.MISSAO:
		_radio.observador.preparando(false)
	_reiniciando = ""


func _repor_progresso(missao: String) -> bool:
	if missao == REVISAO:
		_aurora_brain.reiniciar()
	if not progresso.confirmar_reinicio(missao):
		_comemorar.destacar(Configuracoes.localizar("Não foi possível gravar o progresso após o reset."))
		return false
	_estudo(missao).limpar()
	aplicar_mundo(false)
	if _bancada != null and _bancada.estudo.missao == missao:
		_atualizar_painel()
	return true


## Os portões e painéis que a missão do CRT destrava (os da sala do servidor).
func _objetos_da_missao() -> Array[Objeto]:
	var lista: Array[Objeto] = []
	for filho in get_children():
		if filho is Objeto and filho.dados.get("interacao", "") in ["porta", "painel"]:
			lista.append(filho)
	return lista


## O shell terminou. Só a bancada dele perde o PTY.
func _ao_encerrar_sessao(_codigo: int, bancada: Bancada) -> void:
	if bancada == _bancada:
		sair_do_terminal()
	_descartar_terminal(bancada)
	_ao_mudar_contexto(roteador.atual, roteador.atual)


func _descartar_terminal(bancada: Bancada) -> void:
	var t := bancada.terminal
	if t.identidade == "crt":
		_radio.acompanhar(null)
	_bancadas.erase(t.identidade)
	t.liberar_sessao()
	t.hide()
	t.queue_free()
	bancada.terminal = null


func fala_visivel() -> String:
	return _fala.text if _caixa.visible else ""


func _criar_pinguim(personagem: String, posicao: Vector2, direcao: int) -> Pinguim:
	var p := Pinguim.new()
	p.process_mode = Node.PROCESS_MODE_PAUSABLE
	p.personagem = personagem
	p.position = posicao
	p.direcao = direcao
	add_child(p)
	return p


func _criar_camera() -> void:
	var camera := Camera2D.new()
	camera.name = "Camera"
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = mapa.largura * GerenciadorTiles.PECA
	camera.limit_bottom = mapa.altura * GerenciadorTiles.PECA
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	jogador.add_child(camera)
	camera.make_current()


func _criar_interface() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	_dica = Label.new()
	_dica.add_theme_font_size_override("font_size", 10)
	_dica.add_theme_color_override("font_color", COR_FOSFORO)
	_dica.position = Vector2(8, 340)
	camada.add_child(_dica)
	_caixa = PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(COR_TELA, 0.92)
	estilo.border_color = COR_FOSFORO
	estilo.set_border_width_all(1)
	estilo.set_content_margin_all(8)
	_caixa.add_theme_stylebox_override("panel", estilo)
	_caixa.position = Vector2(40, 280)
	_caixa.custom_minimum_size = Vector2(560, 0)
	_fala = Label.new()
	_fala.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fala.add_theme_font_size_override("font_size", 10)
	_fala.add_theme_color_override("font_color", Color("#d5e9c2"))
	_caixa.add_child(_fala)
	_caixa.hide()
	camada.add_child(_caixa)
	_comemorar = Aviso.new()
	_comemorar.add_theme_color_override("font_color", COR_FOSFORO)
	camada.add_child(_comemorar)


func _criar_camada_terminal() -> void:
	var interface := INTERFACE_TERMINAL.instantiate()
	_camada_terminal = interface.get_node("Terminal")
	_moldura = interface.get_node("Terminal/Moldura")
	_dica_terminal = interface.get_node("Terminal/Moldura/Atalhos")
	objetivo = interface.get_node("Objetivos/Painel")
	_pausa = interface.get_node("Pausa/Fundo")
	_pausa.get_node("Aviso").text = Configuracoes.localizar("PAUSA\n\nEsc ou %s para voltar\nR para reiniciar a missão\nM para salvar e ir ao menu principal") % (
		"Ctrl+Shift+F12" if Controles.funcoes_com_modificador else "F12")
	_tempo_dica = interface.get_node("TempoDica")
	_radio.instalar_interface(interface.get_node("Radio/Aviso"))
	add_child(interface)
	objetivo.passos.pressed.connect(alternar_primeiros_passos)
	objetivo.proxima.pressed.connect(abrir_proxima_atividade)
	_tempo_dica.timeout.connect(func() -> void: _ao_mudar_contexto(roteador.atual, roteador.atual))


## Acoplado: a parte de baixo da tela, com a estação visível em cima. Tela cheia: tudo.
func _posicionar_terminal(tela_cheia: bool) -> void:
	var t := tela()
	var topo := 0.0 if tela_cheia else roundf(t.y * (1.0 - ACOPLADO))
	_moldura.position = Vector2(0, topo)
	_moldura.size = Vector2(t.x, t.y - topo)
	_dica_terminal.position = Vector2(0, _moldura.size.y - 11)
	_dica_terminal.size = Vector2(t.x - 4, 10)
	# Com objetivos, o terminal cede uma coluna à direita e o painel mora nela: um não cobre o outro.
	# No modo purista o terminal fica com a largura toda (o painel só aparece com F1, por cima).
	var purista := TerminalVivo.purista
	var coluna := objetivo.custom_minimum_size.x + 6.0 if not objetivo.titulo.text.is_empty() and _moldura.visible and not purista else 0.0
	var topo_painel := topo + 4.0 if _moldura.visible and not purista else 6.0
	objetivo.posicionar(t, topo_painel, _moldura.visible)
	if terminal != null:
		terminal.position = Vector2(2, 2)
		terminal.size = _moldura.size - Vector2(4 + coluna, 4.0 if purista else 14.0)


## O painel de objetivos e o texto do terminal não se sobrepõem.
func objetivo_livre_do_terminal() -> bool:
	if terminal == null or not terminal.is_visible_in_tree() or not objetivo.visible:
		return true
	var area_terminal := Rect2(_moldura.position + terminal.position, terminal.size)
	return not area_terminal.intersects(Rect2(objetivo.position, objetivo.size))


## O labd tem tempo de gravar o trabalho pendente antes de reabrir o menu.
func voltar_ao_menu() -> void:
	_pausa.get_node("Aviso").text = Configuracoes.localizar("Guardando o trabalho…")
	if not await _cliente_labd.encerrar_e_aguardar():
		return
	get_tree().paused = false
	get_tree().change_scene_to_file("res://cenas/principal.tscn")
