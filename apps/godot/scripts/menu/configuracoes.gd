class_name Configuracoes
extends RefCounted
## As preferências do jogador, num ConfigFile em user://: tela cheia, tamanho da letra do terminal,
## idioma e o último espaço jogado (para o "Continuar").

const ARQUIVO_PADRAO := "user://configuracoes.cfg"
const IDIOMAS := ["pt", "en"]

var arquivo := ARQUIVO_PADRAO
var tela_cheia := false
var tamanho_fonte := AtalhosTerminal.FONTE_PADRAO
var idioma := "pt"
var ultimo_espaco := 0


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
	c.idioma = lido if lido in IDIOMAS else "pt"
	c.ultimo_espaco = clampi(int(cfg.get_value("jogo", "ultimo_espaco", 0)), 0, Saves.QUANTOS)
	return c


func salvar() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "tela_cheia", tela_cheia)
	cfg.set_value("terminal", "tamanho_fonte", tamanho_fonte)
	cfg.set_value("geral", "idioma", idioma)
	cfg.set_value("jogo", "ultimo_espaco", ultimo_espaco)
	cfg.save(arquivo)


## Põe as preferências em uso: modo da janela e letra dos terminais que abrirem.
func aplicar() -> void:
	TerminalVivo.fonte_escolhida = tamanho_fonte
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if tela_cheia else DisplayServer.WINDOW_MODE_WINDOWED)
