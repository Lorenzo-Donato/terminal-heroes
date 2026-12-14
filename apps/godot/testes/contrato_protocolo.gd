extends SceneTree
## Gera pedidos reais da Godot e confere as respostas serializadas pelo teste C++.

const SESSAO := 7
const MISSAO := "silent-radio"

var _falhas := 0


func _initialize() -> void:
	var argumentos := OS.get_cmdline_user_args()
	if argumentos.size() != 2 or not argumentos[0] in ["emitir", "conferir"]:
		printerr("uso: -- emitir|conferir <arquivo>")
		quit(1)
		return
	if argumentos[0] == "emitir":
		_emitir(argumentos[1])
	else:
		_conferir_respostas(argumentos[1])
	quit(0 if _falhas == 0 else 1)


func _emitir(caminho: String) -> void:
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	if arquivo == null:
		_conferir(false, "não foi possível gravar os pedidos")
		return
	var tecla := InputEventKey.new()
	tecla.pressed = true
	tecla.keycode = KEY_C
	tecla.ctrl_pressed = true
	var texto := InputEventKey.new()
	texto.pressed = true
	texto.unicode = "ç".unicode_at(0)
	var pedidos := [
		ProtocoloLabd.ola(),
		ProtocoloLabd.abrir_sessao(MISSAO, 80, 24, "pc-edicao"),
		ProtocoloLabd.validar(MISSAO, SESSAO),
		ProtocoloLabd.reiniciar(MISSAO),
		ProtocoloLabd.teclar(SESSAO, tecla),
		ProtocoloLabd.teclar(SESSAO, texto),
		ProtocoloLabd.colar(SESSAO, "uma linha\noutra ação"),
		ProtocoloLabd.redimensionar(SESSAO, 100, 30),
		ProtocoloLabd.rolar(SESSAO, -15000),
		ProtocoloLabd.rolar_ao_fim(SESSAO),
		ProtocoloLabd.buscar(SESSAO, "ação", false),
		ProtocoloLabd.trecho(SESSAO, -5, 10),
		ProtocoloLabd.simples("ocultar", SESSAO),
		ProtocoloLabd.simples("mostrar", SESSAO),
		ProtocoloLabd.simples("fechar", SESSAO),
		ProtocoloLabd.encerrar(),
	]
	for pedido in pedidos:
		arquivo.store_string(ProtocoloLabd.codificar(pedido))
	_conferir(arquivo.get_error() == OK, "gravar pedidos da Godot")


func _conferir_respostas(caminho: String) -> void:
	var arquivo := FileAccess.open(caminho, FileAccess.READ)
	if arquivo == null:
		_conferir(false, "não foi possível ler as respostas")
		return
	var expectativas := {
		"ola": {"versao": ProtocoloLabd.VERSAO, "labd": "contrato", "encerramento": true},
		"sessao_aberta": {"sessao": SESSAO, "host": "radio", "titulo": "O rádio", "colunas": 80,
			"missao": MISSAO, "terminal": "pc-edicao", "usuario": "penguin", "papel": "Edição",
			"linhas": 24, "objetivos": ["Conferir"], "validavel": true, "dicas": ["Dica"]},
		"grade": {"sessao": SESSAO, "revisao": 3, "colunas": 2, "linhas": 3},
		"grade_delta": {"sessao": SESSAO, "revisao": 4, "colunas": 2, "linhas": 3},
		"validacao": {"missao": MISSAO, "sessao": SESSAO, "revisao": 11, "objetivos": [true, false],
			"completa": false, "observados": [true, false], "sondas": {"portadora": true}},
		"busca": {"sessao": SESSAO, "texto": "ação", "linha": 4, "coluna": 2, "comprimento": 4, "indice": 1, "total": 2},
		"trecho": {"sessao": SESSAO, "de": 4, "linhas": ["ação", "sinal ativo"]},
		"sessao_encerrada": {"sessao": SESSAO, "codigo": 3},
		"missao_reiniciada": {"missao": MISSAO},
		"erro": {"motivo": "sessão indisponível"},
	}
	var grade_atual := {}
	while arquivo.get_position() < arquivo.get_length():
		var resposta := ProtocoloLabd.decodificar(arquivo.get_line())
		var tipo := str(resposta.get("tipo", ""))
		var chave := "grade_delta" if tipo == "grade" and resposta.has("alteradas") else tipo
		if not expectativas.has(chave):
			_conferir(false, "resposta desconhecida ou duplicada: " + chave)
			continue
		_conferir_campos(chave, resposta, expectativas[chave])
		expectativas.erase(chave)
		if chave == "grade":
			grade_atual = _conferir_grade(resposta)
		elif chave == "grade_delta":
			grade_atual = _conferir_grade_delta(grade_atual, resposta)
	_conferir(expectativas.is_empty(), "faltaram respostas: %s" % str(expectativas.keys()))


func _conferir_grade(resposta: Dictionary) -> Dictionary:
	_conferir_campos("cursor", resposta.get("cursor", {}), {"coluna": 1, "linha": 0, "visivel": true})
	_conferir_campos("rolagem", resposta.get("rolagem", {}), {"total": 3, "deslocamento": 0, "visivel": 3})
	var linhas: Array = resposta.get("conteudo", [])
	_conferir(linhas.size() == 3 and GradeTerminal.texto_da_linha(linhas[0]).strip_edges() == "é",
		"conteúdo UTF-8 da grade")
	return resposta


func _conferir_grade_delta(anterior: Dictionary, resposta: Dictionary) -> Dictionary:
	_conferir(resposta.has("alteradas") and not resposta.has("conteudo"), "delta envia apenas alteradas")
	var aplicada := GradeTerminal.aplicar(anterior, resposta)
	var linhas: Array = aplicada.get("conteudo", [])
	_conferir(linhas.size() == 3 and GradeTerminal.texto_da_linha(linhas[0]).strip_edges() == "é"
		and GradeTerminal.texto_da_linha(linhas[2]).strip_edges() == "!",
		"grade incremental recompõe linha alterada preservando o restante")
	return aplicada


func _conferir_campos(tipo: String, resposta: Dictionary, campos: Dictionary) -> void:
	for campo in campos:
		_conferir(resposta.has(campo) and resposta[campo] == campos[campo], "%s.%s" % [tipo, campo])


func _conferir(certo: bool, mensagem: String) -> void:
	if not certo:
		printerr("FALHOU: ", mensagem)
		_falhas += 1
