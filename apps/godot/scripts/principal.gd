extends Control
## Tela inicial. Enter entra na estação polar (M3), onde o CRT abre o terminal vivo.
## O terminal abre por cima da estação (M4); as missões validadas chegam no M5 (docs/roadmap.md).

const PROMPT := "penguin@antarctica:~$ whoami"
const PISCAR_SEGUNDOS := 0.5

@onready var _linha: Label = %Linha

var _tempo := 0.0
var _cursor_visivel := true


func _ready() -> void:
	_atualizar_linha()


func _process(delta: float) -> void:
	_tempo += delta
	if _tempo >= PISCAR_SEGUNDOS:
		_tempo = 0.0
		_cursor_visivel = not _cursor_visivel
		_atualizar_linha()


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventKey and evento.pressed and evento.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_tree().change_scene_to_file("res://cenas/estacao.tscn")


func _atualizar_linha() -> void:
	_linha.text = PROMPT + (" █" if _cursor_visivel else "  ")
