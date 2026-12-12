class_name Configuracoes
extends RefCounted
## As preferências do jogador, num ConfigFile em user://: tela cheia, idioma, o último espaço jogado
## (para o "Continuar") e a aparência e os atalhos do terminal (letra, cursor, contraste, modo
## purista, Ctrl+C copiando a seleção e linhas de histórico).

const ARQUIVO_PADRAO := "user://configuracoes.cfg"
static var idioma_ativo := "pt"
static var sons_ativos := true
const PERFIS := ["Filhote", "Explorador", "Veterano"]
static var perfil_ativo := "Explorador"
const HISTORICOS := [5000, 10000, 50000]

var arquivo := ARQUIVO_PADRAO
var tela_cheia := false
var tamanho_fonte := AtalhosTerminal.FONTE_PADRAO
var idioma := "pt"
var perfil := "Explorador"
var ultimo_espaco := 0
var estilo_cursor := "bloco"
var cursor_pisca := true
var alto_contraste := false
var purista := false
var ctrl_c_copia := true
var historico := ClienteLabd.HISTORICO_PADRAO
var som_estacao := true
var atalhos_com_modificador := false


static func carregar(caminho := ARQUIVO_PADRAO) -> Configuracoes:
	var c := Configuracoes.new()
	c.arquivo = caminho
	var cfg := ConfigFile.new()
	if cfg.load(caminho) != OK:
		return c
	c.tela_cheia = bool(cfg.get_value("video", "tela_cheia", false))
	c.tamanho_fonte = clampi(int(cfg.get_value("terminal", "tamanho_fonte", AtalhosTerminal.FONTE_PADRAO)),
		AtalhosTerminal.FONTE_MINIMA, AtalhosTerminal.FONTE_MAXIMA)
	var lido := str(cfg.get_value("geral", "idioma", "pt"))
	c.idioma = lido if CatalogoIdiomas.idiomas().has(lido) else CatalogoIdiomas.PADRAO
	var perfil_lido := str(cfg.get_value("jogo", "perfil", "Explorador"))
	if perfil_lido in PERFIS:
		c.perfil = perfil_lido
	c.ultimo_espaco = clampi(int(cfg.get_value("jogo", "ultimo_espaco", 0)), 0, Saves.QUANTOS)
	var cursor := str(cfg.get_value("terminal", "estilo_cursor", "bloco"))
	c.estilo_cursor = cursor if cursor in TerminalVivo.ESTILOS_CURSOR else "bloco"
	c.cursor_pisca = bool(cfg.get_value("terminal", "cursor_pisca", true))
	c.alto_contraste = bool(cfg.get_value("terminal", "alto_contraste", false))
	c.purista = bool(cfg.get_value("terminal", "purista", false))
	c.ctrl_c_copia = bool(cfg.get_value("atalhos", "ctrl_c_copia", true))
	c.som_estacao = bool(cfg.get_value("audio", "estacao", true))
	c.atalhos_com_modificador = bool(cfg.get_value("atalhos", "funcoes_com_ctrl_shift", false))
	var linhas := int(cfg.get_value("terminal", "historico", ClienteLabd.HISTORICO_PADRAO))
	c.historico = linhas if linhas in HISTORICOS else ClienteLabd.HISTORICO_PADRAO
	return c


func salvar() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "tela_cheia", tela_cheia)
	cfg.set_value("terminal", "tamanho_fonte", tamanho_fonte)
	cfg.set_value("geral", "idioma", idioma)
	cfg.set_value("jogo", "ultimo_espaco", ultimo_espaco)
	cfg.set_value("jogo", "perfil", perfil)
	cfg.set_value("terminal", "estilo_cursor", estilo_cursor)
	cfg.set_value("terminal", "cursor_pisca", cursor_pisca)
	cfg.set_value("terminal", "alto_contraste", alto_contraste)
	cfg.set_value("terminal", "purista", purista)
	cfg.set_value("terminal", "historico", historico)
	cfg.set_value("atalhos", "ctrl_c_copia", ctrl_c_copia)
	cfg.set_value("audio", "estacao", som_estacao)
	cfg.set_value("atalhos", "funcoes_com_ctrl_shift", atalhos_com_modificador)
	cfg.save(arquivo)


## Põe as preferências em uso: modo da janela e letra dos terminais que abrirem.
func aplicar() -> void:
	idioma_ativo = idioma
	perfil_ativo = perfil
	sons_ativos = som_estacao
	Controles.funcoes_com_modificador = atalhos_com_modificador
	TerminalVivo.fonte_escolhida = tamanho_fonte
	TerminalVivo.estilo_cursor = estilo_cursor
	TerminalVivo.cursor_pisca = cursor_pisca
	TerminalVivo.alto_contraste = alto_contraste
	TerminalVivo.purista = purista
	AtalhosTerminal.ctrl_c_copia = ctrl_c_copia
	ClienteLabd.historico = historico
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if tela_cheia else DisplayServer.WINDOW_MODE_WINDOWED)


static func localizar(padrao: String, grupo := "interface", chave := "") -> String:
	var id := padrao if chave.is_empty() else chave
	var fonte := CatalogoIdiomas.texto(CatalogoIdiomas.PADRAO, grupo, id, padrao)
	return CatalogoIdiomas.texto(idioma_ativo, grupo, id, fonte)


## Guarda só o modo purista (Ctrl+Shift+P no jogo), sem mexer no resto do arquivo.
static func guardar_purista(ligado: bool, caminho := ARQUIVO_PADRAO) -> void:
	var c := carregar(caminho)
	c.purista = ligado
	c.salvar()


## Guarda só o tamanho da letra (Ctrl+= e Ctrl+- no jogo).
static func guardar_fonte(tamanho: int, caminho := ARQUIVO_PADRAO) -> void:
	var c := carregar(caminho)
	c.tamanho_fonte = clampi(tamanho, AtalhosTerminal.FONTE_MINIMA, AtalhosTerminal.FONTE_MAXIMA)
	c.salvar()
