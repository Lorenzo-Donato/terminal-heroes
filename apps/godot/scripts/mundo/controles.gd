class_name Controles
extends RefCounted
## Ações do mundo: WASD ou setas para andar, E ou espaço para interagir. Registradas em código
## para ficarem num lugar só, legível e testável.

const ACOES := {
	"mover_cima": [KEY_W, KEY_UP],
	"mover_baixo": [KEY_S, KEY_DOWN],
	"mover_esquerda": [KEY_A, KEY_LEFT],
	"mover_direita": [KEY_D, KEY_RIGHT],
	"interagir": [KEY_E, KEY_SPACE],
}


static func registrar() -> void:
	for acao in ACOES:
		if InputMap.has_action(acao):
			continue
		InputMap.add_action(acao)
		for tecla in ACOES[acao]:
			var evento := InputEventKey.new()
			evento.physical_keycode = tecla
			InputMap.action_add_event(acao, evento)
