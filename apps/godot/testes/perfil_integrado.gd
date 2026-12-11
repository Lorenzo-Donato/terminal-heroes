extends SceneTree
## Medição reproduzível com renderizador, PTY, labd e Podman reais (sem limiar de FPS no CI).
## TH_LABD=... godot --path apps/godot --max-fps 60 --script res://testes/perfil_integrado.gd

const PRAZO := 60.0
const REPETICOES := 12

var _terminal: TerminalVivo
var _grades := 0
var _bytes_grade := 0
var _falha := ""


func _initialize() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	_terminal = TerminalVivo.new()
	_terminal.conectar_ao_abrir = false
	_terminal.size = Vector2(800, 500)
	root.add_child(_terminal)
	_terminal.cliente.mensagem_recebida.connect(_contar_grade)
	_terminal.falha.connect(func(motivo: String) -> void: _falha = motivo)
	_terminal.conectar()
	if not await _esperar(func() -> bool: return (_terminal.sessao > 0
			and _terminal.texto_visivel().contains("penguin@antarctica")), PRAZO):
		_terminar("não abriu o PTY: " + _falha)
		return
	var ocioso := await _quadros(120)
	var latencias: Array[float] = []
	for i in REPETICOES:
		var marca := "LAT_%04d" % i
		var inicio := Time.get_ticks_usec()
		_enviar("printf '%%s%%s\\n' LAT_ %04d" % i)
		if not await _esperar(func() -> bool: return _terminal.texto_visivel().contains(marca), PRAZO):
			_terminar("sem resposta de eco %d: %s" % [i, _falha])
			return
		latencias.append(float(Time.get_ticks_usec() - inicio) / 1000.0)
	var quadro_saida: Array[float] = []
	var anterior := Time.get_ticks_usec()
	var inicio_saida := anterior
	_enviar("seq 1 4000; printf '%s%s\\n' FIM_ SAIDA")
	while (not _terminal.texto_visivel().contains("FIM_SAIDA")
			and Time.get_ticks_usec() - inicio_saida < int(PRAZO * 1000000.0)):
		await process_frame
		var agora := Time.get_ticks_usec()
		quadro_saida.append(float(agora - anterior) / 1000.0)
		anterior = agora
	if not _terminal.texto_visivel().contains("FIM_SAIDA"):
		_terminar("saída longa não terminou: " + _falha)
		return
	var tempo_saida := float(Time.get_ticks_usec() - inicio_saida) / 1000.0
	print("perfil_integrado: ", JSON.stringify({
		"display": DisplayServer.get_name(),
		"fps_ultimo": Engine.get_frames_per_second(),
		"ociosidade_p50_ms": _percentil(ocioso, 0.50),
		"ociosidade_p95_ms": _percentil(ocioso, 0.95),
		"saida_p50_ms": _percentil(quadro_saida, 0.50),
		"saida_p95_ms": _percentil(quadro_saida, 0.95),
		"latencia_p50_ms": _percentil(latencias, 0.50),
		"latencia_p95_ms": _percentil(latencias, 0.95),
		"saida_4000_linhas_ms": snapped(tempo_saida, 0.01),
		"grades": _grades,
		"bytes_grades": _bytes_grade,
	}))
	quit(0)


func _contar_grade(mensagem: Dictionary) -> void:
	if mensagem.get("tipo") == "grade" and mensagem.get("sessao") == _terminal.sessao:
		_grades += 1
		_bytes_grade += ProtocoloLabd.codificar(mensagem).to_utf8_buffer().size()


func _enviar(comando: String) -> void:
	_terminal.cliente.enviar({"tipo": "teclar", "sessao": _terminal.sessao, "texto": comando})
	_terminal.cliente.enviar({"tipo": "teclar", "sessao": _terminal.sessao, "tecla": "Enter", "modificadores": []})


func _quadros(quantidade: int) -> Array[float]:
	var tempos: Array[float] = []
	var anterior := Time.get_ticks_usec()
	for _i in quantidade:
		await process_frame
		var agora := Time.get_ticks_usec()
		tempos.append(float(agora - anterior) / 1000.0)
		anterior = agora
	return tempos


func _esperar(condicao: Callable, segundos: float) -> bool:
	var inicio := Time.get_ticks_usec()
	while not condicao.call() and Time.get_ticks_usec() - inicio < int(segundos * 1000000.0):
		if not _falha.is_empty():
			return false
		await process_frame
	return condicao.call()


static func _percentil(valores: Array[float], parte: float) -> float:
	if valores.is_empty():
		return -1.0
	var copia := valores.duplicate()
	copia.sort()
	return snapped(copia[mini(copia.size() - 1, int(floorf((copia.size() - 1) * parte)))], 0.01)


func _terminar(motivo: String) -> void:
	printerr("perfil_integrado FALHOU: ", motivo)
	quit(1)
