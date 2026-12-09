extends SceneTree
## Ponta a ponta: Godot → labd servir → Podman → bash no laboratório → libghostty-vt → grade na tela.
## Precisa do labd compilado com TH_GHOSTTY=ON (TH_LABD aponta para ele) e do Podman.
## godot --headless --path apps/godot --script res://testes/ponta_a_ponta.gd

const PRAZO_SEGUNDOS := 120.0

var _terminal: TerminalVivo
var _etapa := -1
var _tempo := 0.0
var _falha := ""
var _contexto := {}


func _initialize() -> void:
	_terminal = TerminalVivo.new()
	_terminal.conectar_ao_abrir = false
	_terminal.size = Vector2(640, 360)
	_terminal.falha.connect(func(motivo: String) -> void: _falha = motivo)
	_terminal.missao_aberta.connect(func(contexto: Dictionary) -> void: _contexto = contexto)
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
				if str(_contexto.get("titulo", "")).is_empty() or _contexto.get("objetivos", []).is_empty():
					return _terminar(false, "o labd não mandou título e objetivos da missão: %s" % _contexto)
				_digitar("echo PINGUIM-$((6*7))")
				_etapa = 1
		1:
			if tela.contains("PINGUIM-42"):
				_digitar("cd /tmp && pwd")
				_etapa = 2
		2:
			if tela.contains("penguin@antarctica:/tmp$"):
				_digitar("seq 1 200")
				_etapa = 3
		3:
			if tela.contains("200\npenguin@antarctica:/tmp$"):
				_terminal.cliente.enviar(ProtocoloLabd.rolar(_terminal.sessao, -100))
				_etapa = 4
		4:
			if not GradeTerminal.no_fim(_terminal.grade):
				var erro := _conferir_historico()
				if not erro.is_empty():
					return _terminar(false, erro + "; tela:\n" + tela)
				_digitar("echo FIM-$((1+1))")
				_etapa = 5
		5:
			if tela.contains("\nFIM-2") and GradeTerminal.no_fim(_terminal.grade):
				return _terminar(true, "contexto da missão vindo do labd, prompt, comando, cd persistente, histórico, seleção e volta ao fim na grade")
	return false


## Com a vista 100 linhas acima, a tela mostra números do meio do seq, e a seleção de uma
## linha devolve o número dela.
func _conferir_historico() -> String:
	var grade := _terminal.grade
	var conteudo: Array = grade["conteudo"]
	for i in conteudo.size():
		var texto := GradeTerminal.texto_da_linha(conteudo[i])
		if texto.is_valid_int():
			if int(texto) > 150:
				return "a vista não subiu no histórico (primeiro número: %s)" % texto
			var linha := GradeTerminal.deslocamento(grade) + i
			var copiado := GradeTerminal.texto_selecionado(grade, Vector2i(0, linha), Vector2i(10, linha))
			return "" if copiado == texto else "seleção copiou \"%s\" em vez de \"%s\"" % [copiado, texto]
	return "nenhum número do seq na vista do histórico"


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
