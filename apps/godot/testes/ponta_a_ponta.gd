extends SceneTree
## Ponta a ponta: Godot → labd servir → Podman → bash no laboratório → libghostty-vt → grade na tela.
## Depois, a Permission Gate (M5): resolve a missão no terminal e o labd confere de fora que ela
## ficou completa; reiniciar volta ao começo.
## Precisa do labd compilado com TH_GHOSTTY=ON (TH_LABD aponta para ele) e do Podman.
## godot --headless --path apps/godot --script res://testes/ponta_a_ponta.gd

const PRAZO_SEGUNDOS := 120.0

var _terminal: TerminalVivo
var _etapa := -1
var _tempo := 0.0
var _falha := ""
var _contexto := {}
var _validacao := {}
var _encerradas := 0


func _initialize() -> void:
	_terminal = TerminalVivo.new()
	_terminal.conectar_ao_abrir = false
	_terminal.size = Vector2(640, 360)
	_terminal.falha.connect(func(motivo: String) -> void: _falha = motivo)
	_terminal.missao_aberta.connect(func(contexto: Dictionary) -> void: _contexto = contexto)
	_terminal.validacao.connect(func(estado: Dictionary) -> void: _validacao = estado)
	_terminal.sessao_encerrada.connect(func(_codigo: int) -> void: _encerradas += 1)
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
				_terminal.missao = "permission-gate"
				_contexto = {}
				var t := _terminal.tamanho_em_celulas()
				_terminal.cliente.enviar(ProtocoloLabd.abrir_sessao("permission-gate", t.x, t.y))
				_etapa = 6
		_:
			return _permission_gate(tela)
	return false


## M5: a missão começa incompleta, fica completa com grupo + 640, e reiniciar volta ao começo.
func _permission_gate(tela: String) -> bool:
	match _etapa:
		6:
			if tela.contains("penguin@oficina:~$") and _contexto.get("validavel", false):
				_terminal.validar()
				_etapa = 7
		7:
			if not _validacao.is_empty():
				if _validacao.get("completa", true):
					return _terminar(false, "a Permission Gate começou completa: %s" % _validacao)
				_validacao = {}
				_digitar("chmod 777 oficina/porta.conf && echo ERRADO-$((3+3))")
				_etapa = 8
		8:
			if tela.contains("\nERRADO-6"):
				_terminal.validar()
				_etapa = 9
		9:
			if not _validacao.is_empty():
				if _validacao.get("completa", true):
					return _terminar(false, "chmod 777 foi aceito: %s" % _validacao)
				_validacao = {}
				_digitar("chgrp oficina oficina/porta.conf && chmod 640 oficina/porta.conf && echo CERTO-$((2+2))")
				_etapa = 10
		10:
			if tela.contains("\nCERTO-4"):
				_terminal.validar()
				_etapa = 11
		11:
			if not _validacao.is_empty():
				if not _validacao.get("completa", false):
					return _terminar(false, "grupo oficina e 640 não completou a missão: %s; tela:\n%s" % [_validacao, tela])
				_validacao = {}
				_encerradas = 0
				_terminal.reiniciar_missao()
				_etapa = 12
		12:
			if _encerradas > 0:
				_terminal.cliente.enviar(ProtocoloLabd.validar("permission-gate"))
				_etapa = 13
		13:
			if not _validacao.is_empty():
				if _validacao.get("completa", true):
					return _terminar(false, "depois de reiniciar a missão continuou completa")
				return _terminar(true, "treino (contexto, prompt, cd, histórico, seleção) e Permission Gate (777 recusado, grupo + 640 aceito, reinício)")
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
