class_name Estacao
extends Node2D
## A estação polar (M3 e M4): mapa gerado pelo GeradorMapa, desenhado com o GerenciadorTiles
## (paredes e água colidem), objetos do PixelLab e os pinguins. O jogador anda em 8 direções, a
## câmera o segue presa ao mapa, e quatro coisas respondem ao botão de interagir: o CRT, o pinguim
## da estação (conversa), a porta trancada do servidor e o painel ao lado dela.
##
## M4: o RoteadorEntrada decide o contexto (exploração, diálogo, terminal acoplado ou em tela
## cheia, pausa). O CRT abre o terminal por cima da estação, sem trocar de cena: sair dele só o
## esconde, e a sessão continua viva no laboratório até o shell terminar. O jogo manda ao labd só
## o nome da missão do CRT; o labd devolve host, título e objetivos, que vão para o painel.
##
## Campanha: o CRT abre a próxima missão (Campanha), o pinguim da estação apresenta cada uma e,
## com o terminal aberto, dá dicas progressivas. M5: a última missão é a Permission Gate. Depois de cada comando o jogo pede ao labd que confira
## os objetivos no laboratório (o labd confere de fora, pelo acesso efetivo). Quando a missão fica
## completa, o portão do servidor abre, a luz do painel fica verde, o pinguim da estação comemora e
## o progresso é salvo. Na pausa, R reinicia a missão: laboratório, portão e progresso voltam ao início.

const ALCANCE := 40.0 # dos pés do jogador até o centro da célula do objeto

const COR_TELA := Color("#0c1612")
const COR_FOSFORO := Color("#85c78a")
const COR_TEXTO := Color("#d5e9c2")
const TELA := Vector2(640, 360) # tamanho mínimo; numa janela de outra proporção sobra mais estação
## Fração de baixo da tela que o terminal acoplado ocupa.
const ACOPLADO := 0.58
## Largura do painel de objetivos; no terminal ele vira uma coluna à direita, fora do texto.
const LARGURA_OBJETIVO := 190.0
const DICA_TERMINAL := "F1: dica   F10: estação   F11: tela cheia   F12: pausa   Ctrl+Shift+H: atalhos   Ctrl+Shift+F: procurar   Ctrl+Shift+P: só o terminal"
## No modo purista, F1 mostra o painel (com a dica) por este tempo, por cima do terminal.
const ESPIAR_SEGUNDOS := 10.0
const DICA_PAUSA := "PAUSA\n\nEsc ou F12 para voltar\nR para reiniciar a missão\nM para o menu principal (o progresso já está salvo)"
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
const FALA_FIM := "Você terminou tudo o que a estação precisava! Quer treinar de novo? O CRT abre a Permission Gate, e R na pausa reinicia a missão."
const DICAS := {
	"crt": "E: usar o terminal",
	"npc": "E: conversar",
	"porta": "E: abrir a porta",
	"painel": "E: ler o painel",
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
## Coisas com que se interage: nome, ponto (centro da célula) e dica.
var interativos: Array[Dictionary] = []
var roteador := RoteadorEntrada.new()
## O terminal da missão do CRT: criado no primeiro uso e mantido (escondido) até a sessão acabar.
var terminal: TerminalVivo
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
var _dicas: Array = []
var _proxima_dica := 0
var _objetivos: Array = []
## Modo purista: F1 mostrou o painel por cima do terminal por alguns segundos.
var _tempo_dica: Timer
var _cumpridos: Array = []
var _validar_em := -1.0
var _reiniciar_ao_abrir := false
var _comemorar: Aviso
## A primeira validação depois de abrir a missão só mostra o estado; os avisos vêm das seguintes.
var _avisar_cumpridos := false


func _ready() -> void:
	Controles.registrar()
	process_mode = Node.PROCESS_MODE_ALWAYS # a estação trata a pausa; o mundo dentro dela para
	y_sort_enabled = true
	tiles = GerenciadorTiles.carregar()
	mapa = GeradorMapa.gerar(semente)
	_desenhar_terreno()
	for info in mapa.objetos:
		var o := Objeto.criar(info)
		o.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(o)
	npc = _criar_pinguim("peng-npc", centro(mapa.npc), 0)
	jogador = _criar_pinguim("peng-000", centro(mapa.inicio), 4)
	jogador.controlado = teclado_move_jogador
	_criar_camera()
	interativos.append({"nome": "npc", "ponto": npc.position, "dica": DICAS["npc"]})
	for info in mapa.objetos:
		if not str(info["interacao"]).is_empty():
			interativos.append({"nome": info["interacao"], "ponto": centro(info["celula"]), "dica": DICAS[info["interacao"]]})
	_criar_interface()
	_criar_camada_terminal()
	clima = Clima.new()
	add_child(clima)
	progresso = Progresso.carregar(arquivo_progresso)
	aplicar_mundo(false)
	roteador.mudou.connect(_ao_mudar_contexto)
	get_viewport().size_changed.connect(_ao_redimensionar_tela)
	_ao_redimensionar_tela()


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
	_pausa.get_child(0).size = t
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
	if _validar_em >= 0.0:
		_validar_em -= delta
		if _validar_em < 0.0 and terminal != null:
			terminal.validar()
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
	else:
		if nome == "npc":
			npc.direcao = Pinguins.direcao_de(jogador.position - npc.position)
			_fala.text = fala_do_npc()
		else:
			_fala.text = (FALAS_ABERTA if porta_aberta else FALAS)[nome]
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
		return FALA_FIM
	var missao := missao_atual()
	if terminal != null and terminal.missao == missao and not _dicas.is_empty():
		return proxima_dica()
	return Campanha.APRESENTACAO[missao]


## A próxima dica da missão do terminal, da mais vaga à mais direta (depois da última, recomeça).
## O pinguim da estação e o F1 no terminal andam pela mesma lista.
func proxima_dica() -> String:
	if _dicas.is_empty():
		return ""
	var dica := "Dica %d de %d: %s" % [_proxima_dica + 1, _dicas.size(), _dicas[_proxima_dica]]
	_proxima_dica = (_proxima_dica + 1) % _dicas.size()
	return dica


## F1 no terminal: a próxima dica aparece no painel de objetivos, sem sair do terminal.
func mostrar_dica() -> void:
	var dica := proxima_dica()
	if dica.is_empty():
		return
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


## Abre (ou reabre) o terminal da missão, acoplado. A primeira vez cria o terminal e pede a sessão
## ao labd; depois só o mostra, com a sessão como estava.
func abrir_terminal(missao: String) -> void:
	if terminal != null and terminal.missao != missao:
		# A missão anterior acabou: o terminal dela sai e o da nova missão abre no lugar.
		terminal.queue_free()
		terminal = null
	if terminal == null:
		_dicas = []
		_proxima_dica = 0
		_dica_objetivo.hide()
		terminal = TerminalVivo.new()
		terminal.missao = missao
		terminal.conectar_ao_abrir = conectar_terminal
		terminal.missao_aberta.connect(_ao_abrir_missao)
		terminal.sessao_encerrada.connect(_ao_encerrar_sessao)
		terminal.validacao.connect(_ao_validar)
		terminal.comando_enviado.connect(func() -> void: _validar_em = ESPERA_VALIDAR)
		terminal.pediu_purista.connect(alternar_purista)
		terminal.fonte_mudou.connect(func(tamanho: int) -> void: Configuracoes.guardar_fonte(tamanho, arquivo_configuracoes))
		terminal.hide()
		_moldura.add_child(terminal)
	roteador.ir(RoteadorEntrada.Contexto.TERMINAL_ACOPLADO)


func alternar_terminal() -> void:
	if roteador.atual == RoteadorEntrada.Contexto.TERMINAL_ACOPLADO:
		roteador.ir(RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA)
	elif roteador.atual == RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA:
		roteador.ir(RoteadorEntrada.Contexto.TERMINAL_ACOPLADO)


func sair_do_terminal() -> void:
	if roteador.no_terminal():
		roteador.ir(RoteadorEntrada.Contexto.EXPLORACAO)


## O labd mandou o contexto da missão: o painel de objetivo mostra o que ele disse.
func _ao_abrir_missao(contexto: Dictionary) -> void:
	_titulo_objetivo.text = str(contexto.get("titulo", ""))
	_objetivos = contexto.get("objetivos", [])
	_cumpridos = []
	_avisar_cumpridos = false
	_dicas = contexto.get("dicas", [])
	_proxima_dica = 0
	_tempo_dica.stop()
	_dica_objetivo.hide()
	_desenhar_objetivos()
	_ao_mudar_contexto(roteador.atual, roteador.atual)
	if _reiniciar_ao_abrir:
		_reiniciar_ao_abrir = false
		terminal.reiniciar_missao()
	elif contexto.get("validavel", false):
		terminal.validar()


func _desenhar_objetivos() -> void:
	var linhas := PackedStringArray()
	for i in _objetivos.size():
		var feito: bool = i < _cumpridos.size() and _cumpridos[i]
		linhas.append(("✓ " if feito else "• ") + str(_objetivos[i]))
	_lista_objetivo.text = "\n".join(linhas)


## O labd conferiu os objetivos no laboratório.
func _ao_validar(estado: Dictionary) -> void:
	var cumpridos: Array = estado.get("objetivos", [])
	if _avisar_cumpridos:
		for i in Aviso.novos_cumpridos(_cumpridos, cumpridos):
			if i < _objetivos.size():
				_comemorar.avisar("✓ " + str(_objetivos[i]))
				executar(EventosMissao.acoes(terminal.missao if terminal != null else "", "objetivo_concluido", i))
	_avisar_cumpridos = true
	_cumpridos = cumpridos
	_desenhar_objetivos()
	var missao := terminal.missao if terminal != null else ""
	if estado.get("completa", false) and missao in Campanha.MISSOES and not progresso.completa(missao):
		concluir_missao(missao)


## Missão cumprida: fica salva, o pinguim da estação comemora, o CRT passa a abrir a próxima e o
## mundo reage pelos eventos da missão (a Permission Gate abre o servidor, a tempestade começa...).
func concluir_missao(missao: String) -> void:
	progresso.marcar(missao, true)
	_dica_objetivo.hide()
	npc.direcao = Pinguins.direcao_de(jogador.position - npc.position)
	_comemorar.avisar("★ Missão concluída: %s ★" % Campanha.TITULOS[missao], true)
	_lista_objetivo.text += "\n\n" + Campanha.PARABENS[missao]
	_fala_pendente = "" # a fala de uma missão anterior já não vale
	executar(EventosMissao.de_momento(EventosMissao.acoes(missao, "missao_concluida")))
	aplicar_mundo(true)


## Põe a estação no estado que o progresso pede: servidor aberto ou trancado, tempo limpo ou
## tempestade. Usado ao carregar, ao concluir e ao reiniciar uma missão.
func aplicar_mundo(animado: bool) -> void:
	var mundo := EventosMissao.estado(progresso)
	if mundo["servidor_aberto"] != porta_aberta:
		porta_aberta = mundo["servidor_aberto"]
		for o in _objetos_da_missao():
			if porta_aberta:
				o.abrir(animado)
			else:
				o.fechar()
	if mundo["clima"] != clima.atual:
		clima.definir(mundo["clima"], animado)


## As ações de momento de um evento: avisos na tela e falas para o pinguim da estação.
func executar(acoes: Array) -> void:
	for acao in acoes:
		match acao.get("tipo", ""):
			"aviso":
				_comemorar.avisar(str(acao["texto"]))
			"fala":
				_fala_pendente = str(acao["texto"])


## Volta a missão do terminal (ou a atual) ao início: laboratório (pelo labd), progresso e o que
## os eventos dela tinham mudado no mundo (o portão fecha, a tempestade volta...).
func reiniciar_missao() -> void:
	var missao := terminal.missao if terminal != null else missao_atual()
	progresso.marcar(missao, false)
	aplicar_mundo(false)
	_cumpridos = []
	_avisar_cumpridos = false
	_desenhar_objetivos()
	if terminal != null and terminal.sessao > 0:
		terminal.reiniciar_missao()
	else:
		# Sem sessão aberta: abre o terminal escondido só para pedir o reinício ao labd.
		_reiniciar_ao_abrir = true
		if terminal == null:
			abrir_terminal(missao)
			sair_do_terminal()


## Os portões e painéis que a missão do CRT destrava (os da sala do servidor).
func _objetos_da_missao() -> Array[Objeto]:
	var lista: Array[Objeto] = []
	for filho in get_children():
		if filho is Objeto and filho.dados.get("interacao", "") in ["porta", "painel"]:
			lista.append(filho)
	return lista


## O shell terminou (exit): volta à exploração e o próximo uso do CRT abre uma sessão nova.
func _ao_encerrar_sessao(_codigo: int) -> void:
	sair_do_terminal()
	if terminal != null:
		terminal.queue_free()
		terminal = null
	_ao_mudar_contexto(roteador.atual, roteador.atual)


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
	_camada_terminal = CanvasLayer.new()
	_camada_terminal.layer = 10
	add_child(_camada_terminal)
	_moldura = Panel.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = COR_TELA
	estilo.border_color = COR_FOSFORO
	estilo.border_width_top = 1
	_moldura.add_theme_stylebox_override("panel", estilo)
	_camada_terminal.add_child(_moldura)
	_dica_terminal = Label.new()
	_dica_terminal.text = DICA_TERMINAL
	_dica_terminal.add_theme_font_size_override("font_size", 8)
	_dica_terminal.add_theme_color_override("font_color", Color(COR_FOSFORO, 0.8))
	_dica_terminal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_moldura.add_child(_dica_terminal)
	_criar_objetivo()
	_pausa = ColorRect.new()
	(_pausa as ColorRect).color = Color(0, 0, 0, 0.6)
	_pausa.size = TELA
	var aviso := Label.new()
	aviso.text = DICA_PAUSA
	aviso.size = TELA
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	aviso.add_theme_color_override("font_color", COR_FOSFORO)
	aviso.add_theme_font_size_override("font_size", 14)
	_pausa.add_child(aviso)
	var camada_pausa := CanvasLayer.new()
	camada_pausa.layer = 20
	add_child(camada_pausa)
	camada_pausa.add_child(_pausa)


func _criar_objetivo() -> void:
	objetivo = PanelContainer.new()
	objetivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(COR_TELA, 0.85)
	estilo.border_color = COR_FOSFORO
	estilo.set_border_width_all(1)
	estilo.set_content_margin_all(6)
	objetivo.add_theme_stylebox_override("panel", estilo)
	objetivo.position = Vector2(TELA.x - LARGURA_OBJETIVO - 6, 6)
	objetivo.custom_minimum_size = Vector2(LARGURA_OBJETIVO, 0)
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objetivo.add_child(coluna)
	_titulo_objetivo = Label.new()
	_titulo_objetivo.add_theme_font_size_override("font_size", 10)
	_titulo_objetivo.add_theme_color_override("font_color", COR_FOSFORO)
	coluna.add_child(_titulo_objetivo)
	_lista_objetivo = Label.new()
	_lista_objetivo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lista_objetivo.add_theme_font_size_override("font_size", 8)
	_lista_objetivo.add_theme_color_override("font_color", COR_TEXTO)
	coluna.add_child(_lista_objetivo)
	_dica_objetivo = Label.new()
	_dica_objetivo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dica_objetivo.add_theme_font_size_override("font_size", 8)
	_dica_objetivo.add_theme_color_override("font_color", Color("#f2d16b"))
	_dica_objetivo.hide()
	coluna.add_child(_dica_objetivo)
	objetivo.hide()
	var camada := CanvasLayer.new()
	# A moldura ocupa toda a largura, inclusive na coluna reservada para o painel.
	camada.layer = _camada_terminal.layer + 1
	add_child(camada)
	camada.add_child(objetivo)
	objetivo.minimum_size_changed.connect(func() -> void:
		objetivo.reset_size()
		_posicionar_objetivo())
	_tempo_dica = Timer.new()
	_tempo_dica.one_shot = true
	_tempo_dica.process_mode = Node.PROCESS_MODE_PAUSABLE
	_tempo_dica.timeout.connect(func() -> void: _ao_mudar_contexto(roteador.atual, roteador.atual))
	add_child(_tempo_dica)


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
	var coluna := LARGURA_OBJETIVO + 6.0 if tem_objetivo() and _moldura.visible and not purista else 0.0
	_posicionar_objetivo()
	if terminal != null:
		terminal.position = Vector2(2, 2)
		terminal.size = _moldura.size - Vector2(4 + coluna, 4.0 if purista else 14.0)


## Ao crescer com uma dica longa, o painel sobe na própria coluna para caber na tela.
func _posicionar_objetivo() -> void:
	var t := tela()
	var topo := _moldura.position.y + 4.0 if _moldura.visible and not TerminalVivo.purista else 6.0
	var limite := maxf(0.0, t.y - objetivo.size.y - 4.0)
	objetivo.position = Vector2(t.x - LARGURA_OBJETIVO - 6, minf(topo, limite))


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
