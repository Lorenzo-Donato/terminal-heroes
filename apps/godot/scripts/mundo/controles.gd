class_name Controles
extends RefCounted
## Ações do jogo: WASD ou setas para andar, Shift segurado para correr, E ou espaço para interagir, Esc ou F12 para pausar,
## F11 para alternar o terminal entre acoplado e tela cheia, F10 para sair dele, F1 para uma dica
## (sem precisar voltar ao pinguim da estação) e, na pausa, R para
## reiniciar a missão. Esc não sai do
## terminal porque o shell precisa dele (vim, less). Registradas em código para ficarem num lugar
## só, legível e testável. Quem decide o que cada ação faz em cada contexto é o RoteadorEntrada.

const ACOES := {
	"mover_cima": [KEY_W, KEY_UP],
	"mover_baixo": [KEY_S, KEY_DOWN],
	"mover_esquerda": [KEY_A, KEY_LEFT],
	"mover_direita": [KEY_D, KEY_RIGHT],
	"correr": [KEY_SHIFT],
	"interagir": [KEY_E, KEY_SPACE],
	"pausar": [KEY_ESCAPE, KEY_F12],
	"terminal_alternar": [KEY_F11],
	"terminal_sair": [KEY_F10],
	"dica": [KEY_F1],
	"reiniciar_missao": [KEY_R],
	"menu_principal": [KEY_M],
}


static var funcoes_com_modificador := false

const FUNCOES_DO_TERMINAL := {
	KEY_F1: "dica", KEY_F10: "terminal_sair", KEY_F11: "terminal_alternar", KEY_F12: "pausar",
}


static func funcao_do_terminal(evento: InputEvent) -> String:
	if not evento is InputEventKey or evento.alt_pressed or evento.meta_pressed:
		return ""
	if evento.ctrl_pressed != funcoes_com_modificador or evento.shift_pressed != funcoes_com_modificador:
		return ""
	var tecla: Key = evento.physical_keycode if evento.physical_keycode != KEY_NONE else evento.keycode
	return FUNCOES_DO_TERMINAL.get(tecla, "")


static func rotulo_funcoes() -> String:
	return "Ctrl+Shift+F1/F10/F11/F12" if funcoes_com_modificador else "F1/F10/F11/F12"


static func registrar() -> void:
	for acao in ACOES:
		if InputMap.has_action(acao):
			continue
		InputMap.add_action(acao)
		for tecla in ACOES[acao]:
			var evento := InputEventKey.new()
			evento.physical_keycode = tecla
			InputMap.action_add_event(acao, evento)
