class_name RoteadorEntrada
extends RefCounted
## Em que contexto o jogo está e o que cada ação faz nele (M4). Um contexto por vez:
##   EXPLORACAO: o pinguim anda; interagir usa o objeto perto; Esc ou F12 pausa.
##   DIALOGO: uma fala aberta; o pinguim para; interagir ou Esc fecha.
##   TERMINAL_ACOPLADO: o terminal ocupa a parte de baixo da tela, por cima da estação, e recebe
##     o teclado; F11 vai para tela cheia, F10 volta à exploração, F12 pausa, F1 dá uma dica.
##   TERMINAL_TELA_CHEIA: igual, com o terminal na tela toda; F11 volta para acoplado.
##   PAUSA: tudo para; Esc ou F12 volta ao contexto de antes.
## Nos terminais, Esc e as outras teclas vão para o shell; só F1, F10, F11 e F12 são do jogo.

signal mudou(anterior: Contexto, atual: Contexto)

enum Contexto { EXPLORACAO, DIALOGO, TERMINAL_ACOPLADO, TERMINAL_TELA_CHEIA, PAUSA }

const NOMES := {
	Contexto.EXPLORACAO: "Exploration",
	Contexto.DIALOGO: "Dialogue",
	Contexto.TERMINAL_ACOPLADO: "TerminalDocked",
	Contexto.TERMINAL_TELA_CHEIA: "TerminalFullscreen",
	Contexto.PAUSA: "Pause",
}

## De onde se pode ir para onde (a pausa volta sempre para o contexto de antes).
const TRANSICOES := {
	Contexto.EXPLORACAO: [Contexto.DIALOGO, Contexto.TERMINAL_ACOPLADO, Contexto.TERMINAL_TELA_CHEIA, Contexto.PAUSA],
	Contexto.DIALOGO: [Contexto.EXPLORACAO, Contexto.PAUSA],
	Contexto.TERMINAL_ACOPLADO: [Contexto.TERMINAL_TELA_CHEIA, Contexto.EXPLORACAO, Contexto.PAUSA],
	Contexto.TERMINAL_TELA_CHEIA: [Contexto.TERMINAL_ACOPLADO, Contexto.EXPLORACAO, Contexto.PAUSA],
	Contexto.PAUSA: [],
}

var atual := Contexto.EXPLORACAO
var _antes_da_pausa := Contexto.EXPLORACAO


## Vai para `novo` se a transição for permitida. Devolve se mudou.
func ir(novo: Contexto) -> bool:
	if novo == atual or not novo in TRANSICOES[atual]:
		return false
	if novo == Contexto.PAUSA:
		_antes_da_pausa = atual
	_trocar(novo)
	return true


func pausar() -> bool:
	return ir(Contexto.PAUSA)


func retomar() -> bool:
	if atual != Contexto.PAUSA:
		return false
	_trocar(_antes_da_pausa)
	return true


func _trocar(novo: Contexto) -> void:
	var anterior := atual
	atual = novo
	mudou.emit(anterior, novo)


func movimento_livre() -> bool:
	return atual == Contexto.EXPLORACAO


func no_terminal() -> bool:
	return atual in [Contexto.TERMINAL_ACOPLADO, Contexto.TERMINAL_TELA_CHEIA]


func nome() -> String:
	return NOMES[atual]


## O que um evento significa no contexto atual: "interagir", "fechar", "pausar", "retomar",
## "terminal_alternar", "terminal_sair", "dica", "menu" ou "" (o evento não é do jogo: segue para quem tem foco,
## como o terminal).
func acao(evento: InputEvent) -> String:
	if not evento.is_pressed() or evento.is_echo():
		return ""
	var f12 := evento is InputEventKey and (evento as InputEventKey).physical_keycode == KEY_F12
	match atual:
		Contexto.EXPLORACAO:
			if evento.is_action("interagir"):
				return "interagir"
			if evento.is_action("pausar"):
				return "pausar"
			if Controles.funcao_do_terminal(evento) == "dica":
				return "dica"
		Contexto.DIALOGO:
			if Controles.funcao_do_terminal(evento) == "dica":
				return "dica"
			if evento.is_action("interagir") or evento.is_action("ui_accept"):
				return "dialogo_avancar"
			if evento.is_action("pausar") and not f12:
				return "fechar"
			if f12:
				return "pausar"
			if evento is InputEventKey:
				match evento.keycode:
					KEY_UP, KEY_PAGEUP: return "dialogo_acima"
					KEY_DOWN, KEY_PAGEDOWN: return "dialogo_abaixo"
		Contexto.TERMINAL_ACOPLADO, Contexto.TERMINAL_TELA_CHEIA:
			if evento is InputEventKey and evento.ctrl_pressed and evento.shift_pressed and not evento.alt_pressed and not evento.meta_pressed:
				var tecla: Key = evento.physical_keycode if evento.physical_keycode != KEY_NONE else evento.keycode
				match tecla:
					KEY_N: return "proxima_atividade"
					KEY_B: return "primeiros_passos"
					KEY_J: return "handbook"
					KEY_PAGEUP: return "painel_acima"
					KEY_PAGEDOWN: return "painel_abaixo"
			return Controles.funcao_do_terminal(evento)
		Contexto.PAUSA:
			if evento.is_action("pausar"):
				return "retomar"
			if evento.is_action("reiniciar_missao"):
				return "reiniciar"
			if evento.is_action("menu_principal"):
				return "menu"
	return ""
