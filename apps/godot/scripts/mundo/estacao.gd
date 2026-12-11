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

const FALAS := {
	"porta": "Trancada. Uma placa diz: \"Sala do servidor. Só com permissão.\"",
	"painel": "O painel pisca: ACESSO NEGADO. O controlador não consegue ler a configuração.",
}
const FALAS_ABERTA := {
	"porta": "Aberta. Dá para passar.",
	"painel": "ACESSO LIBERADO. A luz está verde.",
}
const FALAS_EN := {
	"porta": "Locked. A sign reads: Server room. Authorized access only.",
	"painel": "The panel flashes ACCESS DENIED. The controller cannot read its configuration.",
}
const FALAS_ABERTA_EN := {
	"porta": "Open. You can go through.",
	"painel": "ACCESS GRANTED. The light is green.",
}
const REVISAO := "two-penguin-review"
const TITULO_REVISAO := "Revisão em Dupla"
const FALA_AURORA := "Aurora · Engenharia de operações\nDeixei um script em /srv/antenas/listar.sh. Na bancada de Edição, copie-o para entrega/ e corrija o filtro para listar as antenas ativas. Na bancada de Revisão, execute a cópia e grave a saída em revisao/relatorio.txt. O roteiro está em /srv/antenas/LEIA-ME.txt."
const FALA_AURORA_ENTREGUE := "Aurora · Engenharia de operações\nRecebi o relatório. A lista das antenas ativas está conferida e as duas contas assinaram a entrega."
const BANCADAS_REVISAO := {"pc-edicao": "Edição", "pc-revisao": "Revisão"}
const FALA_AURORA_EN := "Aurora · Operations engineering\nI left a script in /srv/antenas/listar.sh. At Editing, copy it to entrega/ and correct the filter to list active antennas. At Review, run the copy and save its output to revisao/relatorio.txt. Read /srv/antenas/README-en.txt for the full brief."
const FALA_AURORA_ENTREGUE_EN := "Aurora · Operations engineering\nI received the report. The active antennas are confirmed, and both accounts have signed the delivery."
const BANCADAS_REVISAO_EN := {"pc-edicao": "Editing", "pc-revisao": "Review"}

const FALA_FIM := "Você terminou tudo o que a estação precisava! Quer treinar de novo? O CRT abre a Permission Gate, e R na pausa reinicia a missão."
const FALA_FIM_EN := "You fixed everything the station needed! Want to practice again? The CRT opens The Permission Gate, and R in the pause menu resets the mission."
const DICAS := {
	"crt": "E: usar o terminal",
	"npc": "E: conversar",
	"aurora": "E: conversar com Aurora",
	"pc-edicao": "E: usar a bancada de Edição",
	"pc-revisao": "E: usar a bancada de Revisão",
	"porta": "E: abrir a porta",
	"painel": "E: ler o painel",
	"radio": "E: consultar o rádio",
}
const DICAS_EN := {
	"crt": "E: use the terminal",
	"npc": "E: talk",
	"aurora": "E: talk to Aurora",
	"pc-edicao": "E: use the Editing bench",
	"pc-revisao": "E: use the Review bench",
	"porta": "E: open the door",
	"painel": "E: read the panel",
	"radio": "E: check the radio",
}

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
## Coisas com que se interage: nome, ponto (centro da célula) e dica.
var interativos: Array[Dictionary] = []
var roteador := RoteadorEntrada.new()
class Bancada:
	var terminal: TerminalVivo
	var contexto: Dictionary = {}
	var objetivos := EstadoObjetivos.new()
	var proxima_dica := 0
	var dica := ""
	var validar_em := -1.0

var _bancadas: Dictionary[String, Bancada] = {}
var _bancada: Bancada
## O terminal selecionado. As demais bancadas continuam com suas sessões no mesmo labd.
var terminal: TerminalVivo:
	get:
		return _bancada.terminal if _bancada != null else null
var _cliente_labd: ClienteLabd
var _radio := RadioEstacao.new()
var objetivo: PanelContainer
var _dica: Label
var _caixa: PanelContainer
var _fala: Label
var _camada_terminal: CanvasLayer
var _moldura: Panel
var _dica_terminal: Label
var _titulo_objetivo: Label
var _lista_objetivo: Label
var _dica_objetivo: Label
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
		if not str(info["interacao"]).is_empty():
			interativos.append({"nome": info["interacao"], "ponto": centro(info["celula"]), "dica": _dica_interacao(info["interacao"])})
	_criar_interface()
	_criar_camada_terminal()
	clima = Clima.new()
	add_child(clima)
	progresso = Progresso.carregar(arquivo_progresso)
	aplicar_mundo(false)
	roteador.mudou.connect(_ao_mudar_contexto)
	get_viewport().size_changed.connect(_ao_redimensionar_tela)
	_ao_redimensionar_tela()
	_cliente_labd = ClienteLabd.new()
	_cliente_labd.mensagem_recebida.connect(_ao_receber_labd)
	_cliente_labd.desconectado.connect(func(_motivo: String) -> void: _finalizar_reinicio())
	add_child(_cliente_labd)
	_radio.observador.conectar(_cliente_labd, progresso.completa(ObservadorRadio.MISSAO))
	if conectar_terminal:
		_aquecer_labd.call_deferred()


func _aquecer_labd() -> void:
	if not _cliente_labd.conectado():
		_cliente_labd.iniciar()


static func _dica_interacao(nome: String) -> String:
	return str((DICAS_EN if Configuracoes.idioma_ativo == "en" else DICAS).get(nome, ""))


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
		"menu":
			voltar_ao_menu()


func _ao_mudar_contexto(_anterior: RoteadorEntrada.Contexto, atual: RoteadorEntrada.Contexto) -> void:
	jogador.controlado = teclado_move_jogador and roteador.movimento_livre()
	if not roteador.movimento_livre():
		jogador.entrada = Vector2.ZERO
	get_tree().paused = atual == RoteadorEntrada.Contexto.PAUSA
	_pausa.visible = atual == RoteadorEntrada.Contexto.PAUSA
	var no_terminal := roteador.no_terminal()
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
	objetivo.visible = tem_objetivo() and (atual == RoteadorEntrada.Contexto.EXPLORACAO or painel_no_terminal)
	_dica_terminal.visible = not TerminalVivo.purista
	_dica_terminal.text = Controles.rotulo_funcoes() + Configuracoes.texto(
		"  dica · estação · tela cheia · pausa  |  Ctrl+Shift+H atalhos",
		"  hint · station · full screen · pause  |  Ctrl+Shift+H shortcuts")


## O interativo mais perto dos pés do jogador, dentro do alcance, ou {}.
func interativo_perto() -> Dictionary:
	var indice := mais_proximo(jogador.position, interativos.map(func(i: Dictionary) -> Vector2: return i["ponto"]), ALCANCE)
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
			if Configuracoes.idioma_ativo == "en":
				_fala.text = FALA_AURORA_ENTREGUE_EN if progresso.completa(REVISAO) else FALA_AURORA_EN
			else:
				_fala.text = FALA_AURORA_ENTREGUE if progresso.completa(REVISAO) else FALA_AURORA
		"radio":
			_fala.text = _radio.consultar()
			if progresso.completa(ObservadorRadio.MISSAO):
				_fala.text += "\n" + GuiaRadio.conclusao()
			elif missao_atual() == ObservadorRadio.MISSAO:
				_fala.text += "\n" + GuiaRadio.briefing()
		_:
			_fala.text = ((FALAS_ABERTA_EN if porta_aberta else FALAS_EN) if Configuracoes.idioma_ativo == "en"
				else (FALAS_ABERTA if porta_aberta else FALAS))[nome]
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
		return Configuracoes.texto(FALA_FIM, FALA_FIM_EN)
	var missao := missao_atual()
	var crt: Bancada = _bancadas.get("crt")
	if crt != null and crt.terminal.missao == missao:
		var dica := proxima_dica(crt)
		if not dica.is_empty():
			return dica
	return GuiaRadio.briefing() if missao == ObservadorRadio.MISSAO else Campanha.apresentacao(missao)


## A lista de dicas do CRT é compartilhada com o pinguim da entrada.
func proxima_dica(bancada: Bancada) -> String:
	var dicas: Array = bancada.contexto.get("dicas", [])
	if dicas.is_empty():
		return ""
	var indice := bancada.proxima_dica
	bancada.proxima_dica = (indice + 1) % dicas.size()
	return Configuracoes.texto("Dica %d de %d: %s", "Hint %d of %d: %s") % [indice + 1, dicas.size(), dicas[indice]]


## F1 mostra a próxima dica da bancada em uso.
func mostrar_dica() -> void:
	if _bancada == null:
		return
	var dica := proxima_dica(_bancada)
	if dica.is_empty():
		return
	_bancada.dica = dica
	_dica_objetivo.text = dica
	_dica_objetivo.show()
	if TerminalVivo.purista:
		_tempo_dica.start(ESPIAR_SEGUNDOS)
	_ao_mudar_contexto(roteador.atual, roteador.atual)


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
	if not roteador.ir(RoteadorEntrada.Contexto.TERMINAL_ACOPLADO):
		_ao_mudar_contexto(roteador.atual, roteador.atual)


func _criar_bancada(missao: String, identidade: String) -> Bancada:
	var bancada := Bancada.new()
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
	bancada.objetivos.limpar()
	bancada.proxima_dica = 0
	bancada.dica = ""
	if bancada == _bancada:
		_tempo_dica.stop()
		_atualizar_painel()
	if contexto.get("validavel", false):
		bancada.terminal.validar()


func _atualizar_painel() -> void:
	_desenhar_painel()
	_ao_mudar_contexto(roteador.atual, roteador.atual)


func _desenhar_painel() -> void:
	var contexto := _bancada.contexto
	var missao := str(contexto.get("missao", ""))
	var titulo := str(contexto.get("titulo", ""))
	var papel := str(contexto.get("papel", ""))
	if Configuracoes.idioma_ativo == "en":
		papel = {"Edição": "Editing", "Revisão": "Review"}.get(papel, papel)
	if not papel.is_empty():
		titulo += "\n%s · %s" % [papel, contexto.get("usuario", "")]
	elif titulo.is_empty() and terminal != null and BANCADAS_REVISAO.has(terminal.identidade):
		titulo = Configuracoes.texto(TITULO_REVISAO, "Two-Penguin Review") + "\n" + (
			BANCADAS_REVISAO_EN if Configuracoes.idioma_ativo == "en" else BANCADAS_REVISAO)[terminal.identidade]
	_titulo_objetivo.text = titulo
	var objetivos: Array = contexto.get("objetivos", [])
	var linhas := PackedStringArray()
	for i in objetivos.size():
		linhas.append(("✓ " if _bancada.objetivos.cumprido(i) else "• ") + str(objetivos[i]))
	if not missao.is_empty() and progresso.completa(missao):
		var parabens := GuiaRadio.conclusao() if missao == ObservadorRadio.MISSAO else (
			Configuracoes.texto("Relatório entregue a Aurora.", "Report delivered to Aurora.") if missao == REVISAO
			else Campanha.parabens(missao))
		linhas.append("\n" + parabens)
	_lista_objetivo.text = "\n".join(linhas)
	_dica_objetivo.text = _bancada.dica
	_dica_objetivo.visible = not _bancada.dica.is_empty()


func _ao_validar(estado: Dictionary, bancada: Bancada) -> void:
	if bancada.terminal == null or bancada.contexto.is_empty():
		return
	var missao := bancada.terminal.missao
	if missao == _reiniciando or str(estado.get("missao", "")) != missao:
		return
	var objetivos: Array = bancada.contexto.get("objetivos", [])
	if not _validacao_valida(estado, objetivos.size()):
		return
	var novos := bancada.objetivos.atualizar(estado["objetivos"], estado.get("observados", []))
	if bancada == _bancada:
		if not novos.is_empty():
			_radio.sons.tocar(SonsEstacao.Efeito.OBJETIVO)
		for i in novos:
			_comemorar.avisar("✓ " + str(objetivos[i]))
			_ao_evento(EventosMissao.Evento.new(missao, EventosMissao.Gatilho.OBJETIVO_CONCLUIDO, i))
	if estado["completa"] and (missao == REVISAO or missao in Campanha.MISSOES) and not progresso.completa(missao):
		bancada.dica = ""
		concluir_missao(missao)
	if bancada == _bancada:
		_atualizar_painel()


## Confere o que veio do labd antes de emitir eventos ou alterar o save.
static func _validacao_valida(estado: Dictionary, quantidade: int) -> bool:
	var cumpridos: Variant = estado.get("objetivos")
	var completa: Variant = estado.get("completa")
	if not completa is bool or not _lista_booleana(cumpridos, quantidade):
		return false
	if completa and (quantidade == 0 or cumpridos.has(false)):
		return false
	if not estado.has("observados"):
		return true
	var observados: Variant = estado["observados"]
	return _lista_booleana(observados, quantidade) and (not completa or not observados.has(false))


static func _lista_booleana(valores: Variant, quantidade: int) -> bool:
	return valores is Array and valores.size() == quantidade and valores.all(func(v: Variant) -> bool: return v is bool)


## Guarda a conquista e aplica os eventos da campanha quando for uma missão do CRT.
func concluir_missao(missao: String) -> void:
	progresso.marcar(missao, true)
	var titulo := str(Campanha.TITULOS.get(missao, Configuracoes.texto(TITULO_REVISAO, "Two-Penguin Review")))
	_comemorar.avisar(Configuracoes.texto("★ Missão concluída: %s ★", "★ Mission complete: %s ★") % titulo, true)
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
	if not _cliente_labd.conectado() and not _cliente_labd.iniciar():
		return
	_reiniciando = missao
	if missao == ObservadorRadio.MISSAO:
		_radio.observador.preparando(true)
	if terminal != null and terminal.sessao > 0:
		terminal.reiniciar_missao()
	else:
		_cliente_labd.enviar(ProtocoloLabd.reiniciar(missao))


func _ao_receber_labd(mensagem: Dictionary) -> void:
	if _reiniciando.is_empty():
		return
	match mensagem.get("tipo", ""):
		"missao_reiniciada":
			if mensagem.get("missao", "") == _reiniciando:
				_repor_progresso(_reiniciando)
				_finalizar_reinicio()
		"erro":
			if not mensagem.has("terminal") and not mensagem.has("sessao"):
				_finalizar_reinicio()
				_comemorar.avisar(str(mensagem.get("motivo", "")))


func _finalizar_reinicio() -> void:
	if _reiniciando == ObservadorRadio.MISSAO:
		_radio.observador.preparando(false)
	_reiniciando = ""


func _repor_progresso(missao: String) -> void:
	progresso.marcar(missao, false)
	aplicar_mundo(false)
	if _bancada != null and _bancada.contexto.get("missao", "") == missao:
		_bancada.objetivos.limpar()
		_atualizar_painel()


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
	_titulo_objetivo = objetivo.get_node("Coluna/Titulo")
	_lista_objetivo = objetivo.get_node("Coluna/Lista")
	_dica_objetivo = objetivo.get_node("Coluna/Dica")
	_pausa = interface.get_node("Pausa/Fundo")
	_pausa.get_node("Aviso").text = Configuracoes.texto(
		"PAUSA\n\nEsc ou %s para voltar\nR para reiniciar a missão\nM para o menu principal (o progresso já está salvo)",
		"PAUSED\n\nEsc or %s to return\nR to restart the mission\nM for the main menu (progress is saved)") % (
		"Ctrl+Shift+F12" if Controles.funcoes_com_modificador else "F12")
	_tempo_dica = interface.get_node("TempoDica")
	_radio.instalar_interface(interface.get_node("Radio/Aviso"))
	add_child(interface)
	objetivo.minimum_size_changed.connect(func() -> void:
		objetivo.reset_size()
		_posicionar_objetivo())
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
	var coluna := objetivo.custom_minimum_size.x + 6.0 if tem_objetivo() and _moldura.visible and not purista else 0.0
	_posicionar_objetivo()
	if terminal != null:
		terminal.position = Vector2(2, 2)
		terminal.size = _moldura.size - Vector2(4 + coluna, 4.0 if purista else 14.0)


## Ao crescer com uma dica longa, o painel sobe na própria coluna para caber na tela.
func _posicionar_objetivo() -> void:
	var t := tela()
	var topo := _moldura.position.y + 4.0 if _moldura.visible and not TerminalVivo.purista else 6.0
	var limite := maxf(0.0, t.y - objetivo.size.y - 4.0)
	objetivo.position = Vector2(t.x - objetivo.custom_minimum_size.x - 6, minf(topo, limite))


func tem_objetivo() -> bool:
	return not _titulo_objetivo.text.is_empty()


## O painel de objetivos e o texto do terminal não se sobrepõem.
func objetivo_livre_do_terminal() -> bool:
	if terminal == null or not terminal.is_visible_in_tree() or not objetivo.visible:
		return true
	var area_terminal := Rect2(_moldura.position + terminal.position, terminal.size)
	return not area_terminal.intersects(Rect2(objetivo.position, objetivo.size))


## Volta à tela inicial. O progresso é salvo a cada missão, então não há nada a perder; a sessão
## do terminal fecha com a estação (o laboratório continua de onde parou na próxima vez).
func voltar_ao_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://cenas/principal.tscn")
