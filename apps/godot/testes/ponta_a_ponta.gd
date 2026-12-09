extends SceneTree
## Ponta a ponta: Godot → labd servir → Podman → bash no laboratório → libghostty-vt → grade na tela.
## Precisa do labd compilado com TH_GHOSTTY=ON (TH_LABD aponta para ele) e do Podman.
## godot --headless --path apps/godot --script res://testes/ponta_a_ponta.gd

const PRAZO_SEGUNDOS := 120.0

var _terminal: TerminalVivo
var _etapa := -1
var _tempo := 0.0
var _falha := ""


func _initialize() -> void:
	_terminal = TerminalVivo.new()
	_terminal.conectar_ao_abrir = false
	_terminal.size = Vector2(640, 360)
	_terminal.falha.connect(func(motivo: String) -> void: _falha = motivo)
	root.add_child(_terminal)


func _process(delta: float) -> bool:
	_tempo += delta
	if not _falha.is_empty():
		return _terminar(false, "falha do labd: " + _falha)
	if _tempo > PRAZO_SEGUNDOS:
		return _terminar(false, "prazo esgotado na etapa %d; tela:\n%s" % [_etapa, _terminal.texto_visivel()])
	var tela := _terminal.texto_visivel()
	match _etapa:
		-1:
			_terminal.conectar() # depois do _ready do terminal
			_etapa = 0
		0:
			if tela.contains("penguin@antarctica:~$"):
				_digitar("echo PINGUIM-$((6*7))")
				_etapa = 1
		1:
			if tela.contains("PINGUIM-42"):
				_digitar("cd /tmp && pwd")
				_etapa = 2
		2:
			if tela.contains("penguin@antarctica:/tmp$"):
				return _terminar(true, "prompt, comando, resposta e cd persistente desenhados na grade")
	return false


func _digitar(linha: String) -> void:
	_terminal.cliente.enviar({"tipo": "teclar", "sessao": _terminal.sessao, "texto": linha})
	_terminal.cliente.enviar({"tipo": "teclar", "sessao": _terminal.sessao, "tecla": "Enter", "modificadores": []})


func _terminar(sucesso: bool, mensagem: String) -> bool:
	if sucesso:
		print("ponta_a_ponta: ", mensagem)
	else:
		printerr("FALHOU: ", mensagem)
	quit(0 if sucesso else 1)
	return true
