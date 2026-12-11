class_name AtalhosTerminal
extends RefCounted
## Os atalhos que o próprio terminal (o emulador, na Godot) resolve antes de qualquer tecla ir ao
## shell. A regra (ADR 0013) é separar os dois mundos como Kitty e Ghostty fazem: atalho do
## emulador leva Ctrl+Shift, ou Shift com as teclas de rolagem, ou é uma combinação que nenhum
## programa de terminal usa. Assim Ctrl+C, Ctrl+D, Ctrl+Z, Ctrl+R, Ctrl+V, Ctrl+_, Tab, setas,
## Home e End chegam intactos ao Bash, ao Readline, ao Vim, ao Nano, ao Less e ao Tmux.
##
## Exceções pensadas para quem nunca usou terminal (desligáveis em Configurações):
## Ctrl+C com texto selecionado copia (sem seleção continua sendo o SIGINT de sempre).
## Rolagem com Shift só vale quando há histórico: na tela alternativa (Vim, Less) e numa tela sem
## histórico, Shift+setas e Shift+PgUp vão ao programa.
## Funções puras: o terminal pergunta, aqui só se decide.

const COPIAR := "copiar"
const COLAR := "colar"
const AUMENTAR := "aumentar"
const DIMINUIR := "diminuir"
const LETRA_NORMAL := "letra_normal"
const BUSCAR := "buscar"
const SELECIONAR := "selecionar"
const REFERENCIA := "referencia"
const PURISTA := "purista"
const LINHA_ACIMA := "linha_acima"
const LINHA_ABAIXO := "linha_abaixo"
const PAGINA_ACIMA := "pagina_acima"
const PAGINA_ABAIXO := "pagina_abaixo"
const TOPO := "topo"
const FIM := "fim"

const FONTE_PADRAO := 12
const FONTE_MINIMA := 8
const FONTE_MAXIMA := 24

## Ctrl+C com seleção copia (estilo Windows Terminal). Configurações pode desligar.
static var ctrl_c_copia := true

## Referência rápida (Ctrl+Shift+H): atalho e o que faz, na ordem em que aparece.
const REFERENCIA_TEXTO := [
	["Ctrl+Shift+C / Ctrl+Shift+V", "copiar / colar"],
	["Ctrl+Shift+F", "procurar no histórico (Enter ↑, Shift+Enter ↓)"],
	["Ctrl+Shift+Espaço", "selecionar pelo teclado (hjkl, v marca, y copia)"],
	["Shift+PgUp / Shift+PgDn", "rolar uma tela do histórico"],
	["Shift+↑ / Shift+↓", "rolar uma linha"],
	["Shift+Home / Shift+End", "topo do histórico / voltar ao fim"],
	["Ctrl+= / Ctrl+- / Ctrl+0", "letra maior / menor / normal"],
	["Ctrl+Shift+P", "modo purista: só o terminal, sem painéis"],
	["F1 / F10 / F11 / F12", "dica / estação / tela cheia / pausa"],
	["Ctrl+Shift+H ou Esc", "fechar esta referência"],
]


static func referencia() -> Array:
	var itens := REFERENCIA_TEXTO.duplicate(true)
	itens[8][0] = Controles.rotulo_funcoes()
	if Configuracoes.idioma_ativo == "en":
		var acoes := ["copy / paste", "search scrollback (Enter ↑, Shift+Enter ↓)",
			"keyboard selection (hjkl, v marks, y copies)", "scroll a page",
			"scroll a line", "scroll to top / end", "increase / decrease / reset font size",
			"purist mode", "hint / station / full screen / pause", "close this reference"]
		for i in itens.size():
			itens[i][1] = acoes[i]
		itens[2][0] = "Ctrl+Shift+Space"
	return itens


## O atalho da tecla, ou "" se ela deve ir ao programa. tem_historico: há linhas acima da tela
## (fora da tela alternativa).
static func acao(evento: InputEventKey, tem_selecao: bool, tem_historico := true) -> String:
	if not evento.pressed or evento.alt_pressed: # Alt e AltGr (Ctrl+Alt) são sempre do programa
		return ""
	if evento.ctrl_pressed and evento.shift_pressed:
		return _com_ctrl_shift(evento.keycode)
	if evento.ctrl_pressed:
		return _com_ctrl(evento.keycode, tem_selecao)
	if evento.shift_pressed and tem_historico:
		return _rolagem(evento.keycode)
	return ""


static func _com_ctrl_shift(tecla: Key) -> String:
	match tecla:
		KEY_C:
			return COPIAR
		KEY_V:
			return COLAR
		KEY_F:
			return BUSCAR
		KEY_SPACE:
			return SELECIONAR
		KEY_H:
			return REFERENCIA
		KEY_P:
			return PURISTA
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			return AUMENTAR
		KEY_KP_SUBTRACT:
			return DIMINUIR
	return "" # Ctrl+Shift+- é Ctrl+_ (desfazer do Readline): vai ao programa


static func _com_ctrl(tecla: Key, tem_selecao: bool) -> String:
	match tecla:
		KEY_C:
			return COPIAR if tem_selecao and ctrl_c_copia else ""
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			return AUMENTAR
		KEY_MINUS, KEY_KP_SUBTRACT:
			return DIMINUIR
		KEY_0, KEY_KP_0:
			return LETRA_NORMAL
	return ""


static func _rolagem(tecla: Key) -> String:
	match tecla:
		KEY_UP:
			return LINHA_ACIMA
		KEY_DOWN:
			return LINHA_ABAIXO
		KEY_PAGEUP:
			return PAGINA_ACIMA
		KEY_PAGEDOWN:
			return PAGINA_ABAIXO
		KEY_HOME:
			return TOPO
		KEY_END:
			return FIM
	return ""


## Linhas que um atalho de rolagem move (negativo sobe), ou 0 se não é de rolagem. FIM é tratado
## à parte (rolar ao fim).
static func linhas_da_rolagem(atalho: String, linhas_tela: int) -> int:
	var pagina := maxi(1, linhas_tela - 1)
	match atalho:
		LINHA_ACIMA:
			return -1
		LINHA_ABAIXO:
			return 1
		PAGINA_ACIMA:
			return -pagina
		PAGINA_ABAIXO:
			return pagina
		TOPO:
			return -ProtocoloLabd.MAXIMO_ROLAGEM
	return 0


## O tamanho de letra depois do atalho, sempre entre o mínimo e o máximo.
static func tamanho_fonte(atual: int, atalho: String) -> int:
	match atalho:
		AUMENTAR:
			return mini(atual + 2, FONTE_MAXIMA)
		DIMINUIR:
			return maxi(atual - 2, FONTE_MINIMA)
		LETRA_NORMAL:
			return FONTE_PADRAO
	return atual
