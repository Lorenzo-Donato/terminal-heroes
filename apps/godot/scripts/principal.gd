extends Control
## Tela inicial do M0: só prova que o projeto abre com a configuração de pixel art.
## Mundo, terminal e conexão com o labd entram nos marcos M2 a M4 (docs/roadmap.md).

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


func _atualizar_linha() -> void:
	_linha.text = PROMPT + (" █" if _cursor_visivel else "  ")
