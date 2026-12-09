class_name AtalhosTerminal
extends RefCounted
## Os atalhos que o próprio terminal resolve, antes de qualquer tecla ir ao shell. Pensados para
## quem nunca usou terminal, como no Windows Terminal: Ctrl+C copia quando há texto selecionado
## (sem seleção continua sendo o SIGINT de sempre), Ctrl+V cola, Ctrl+= e Ctrl+- mudam o tamanho
## da letra e Ctrl+0 volta ao normal. Ctrl+Shift+C e Ctrl+Shift+V seguem valendo.
## Funções puras: o terminal pergunta, aqui só se decide.

const COPIAR := "copiar"
const COLAR := "colar"
const AUMENTAR := "aumentar"
const DIMINUIR := "diminuir"
const LETRA_NORMAL := "letra_normal"

const FONTE_PADRAO := 12
const FONTE_MINIMA := 8
const FONTE_MAXIMA := 24


## O atalho da tecla, ou "" se ela deve ir ao shell.
static func acao(evento: InputEventKey, tem_selecao: bool) -> String:
	if not evento.pressed or not evento.ctrl_pressed or evento.alt_pressed:
		return ""
	match evento.keycode:
		KEY_C:
			return COPIAR if evento.shift_pressed or tem_selecao else ""
		KEY_V:
			return COLAR
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			return AUMENTAR
		KEY_MINUS, KEY_KP_SUBTRACT:
			return DIMINUIR
		KEY_0, KEY_KP_0:
			return LETRA_NORMAL
	return ""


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
