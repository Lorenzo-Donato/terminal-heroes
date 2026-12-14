extends SceneTree
## Conta linhas reconstruídas e tamanho das grades em um terminal de 80 × 24.
## godot --headless --path apps/godot --script res://testes/perfil_terminal.gd

const QUADROS := 12
const LINHAS := 24

var _terminal: TerminalVivo
var _redesenhadas := 0


func _initialize() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	_terminal = TerminalVivo.new()
	_terminal.conectar_ao_abrir = false
	_terminal.size = Vector2(650, 420)
	root.add_child(_terminal)
	_terminal.set_process(false)
	var grade := _grade()
	_terminal._nova_grade(grade)
	await process_frame
	await process_frame
	var linhas: Variant = _terminal.get("_linhas_renderizadas") if "_linhas_renderizadas" in _terminal else null
	if linhas is Array:
		for linha in linhas:
			linha.draw.connect(func() -> void: _redesenhadas += 1)
	else:
		_terminal.draw.connect(func() -> void: _redesenhadas += LINHAS)
	var cursor := await _medir_cursor()
	var saida := await _medir_saida(grade)
	var delta := {"tipo": "grade", "colunas": 80, "linhas": LINHAS,
		"alteradas": [{"i": LINHAS - 1, "t": [{"c": 0, "t": "saída 000"}]}], "rolagem": {}}
	print("Linhas reconstruídas em %d atualizações: cursor=%d saída de uma linha=%d" % [QUADROS, cursor, saida])
	print("Bytes por grade JSONL: completa=%d incremental=%d" % [
		ProtocoloLabd.codificar(grade).to_utf8_buffer().size(),
		ProtocoloLabd.codificar(delta).to_utf8_buffer().size(),
	])
	var passou := saida > 0
	if linhas is Array:
		passou = cursor == 0 and saida == QUADROS
		_redesenhadas = 0
		TerminalVivo.alto_contraste = not TerminalVivo.alto_contraste
		_terminal._process(0.0)
		await process_frame
		await process_frame
		passou = passou and _redesenhadas == LINHAS
	quit(0 if passou else 1)


func _medir_cursor() -> int:
	_redesenhadas = 0
	for _i in QUADROS:
		_terminal.queue_redraw()
		await process_frame
		await process_frame
	return _redesenhadas


func _medir_saida(grade: Dictionary) -> int:
	_redesenhadas = 0
	for i in QUADROS:
		var nova := grade.duplicate(true)
		nova["conteudo"][LINHAS - 1][0]["t"] = "saída %03d" % i
		_terminal._nova_grade(nova)
		await process_frame
		await process_frame
	return _redesenhadas


func _grade() -> Dictionary:
	var conteudo := []
	for i in LINHAS:
		conteudo.append([{"c": 0, "t": "processo %02d" % i}, {"c": 12, "t": "  estação"}, {"c": 25, "t": " operando"}])
	return {"tipo": "grade", "colunas": 80, "linhas": LINHAS, "conteudo": conteudo, "rolagem": {}}
