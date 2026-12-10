extends SceneTree
## Testes de unidade do frontend: godot --headless --path apps/godot --script res://testes/rodar.gd

const SUITES := [
	preload("res://testes/suites/terminal.gd"),
	preload("res://testes/suites/mundo.gd"),
	preload("res://testes/suites/menu.gd"),
]


func _initialize() -> void:
	var falhas := 0
	for suite in SUITES:
		falhas += suite.new().executar(root)
	print("godot: ", "todas as verificações passaram" if falhas == 0 else "%d falha(s)" % falhas)
	quit(0 if falhas == 0 else 1)
