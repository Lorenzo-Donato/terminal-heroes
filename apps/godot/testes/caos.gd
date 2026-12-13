extends SceneTree
## Cada processo usa uma semente e um save exclusivo. Nenhum comando vai para o host.
var rng := RandomNumberGenerator.new()
var erros := 0
var passo := 0
var premios := {}
var historico := PackedStringArray()


func _initialize() -> void:
	rng.seed = int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() else 17
	_executar.call_deferred()


func _exigir(ok: bool, motivo: String) -> void:
	if not ok:
		erros += 1
		if erros <= 4:
			printerr("seed=%d passo=%d %s %s" % [rng.seed, passo, motivo, historico])


func _executar() -> void:
	# A execução acelerada não acompanha o relógio do dispositivo de áudio.
	Configuracoes.sons_ativos = false
	await _esbarro()
	var e := Estacao.new()
	e.arquivo_progresso = "user://caos-%d-%d.json" % [OS.get_process_id(), rng.seed]
	e.conectar_terminal = false
	root.add_child(e)
	var t := Teatro.new()
	e.teatro = t
	t.evento.connect(_registrar)
	t.instalar(e)
	await process_frame
	await _ruido(t)
	await _passeio(t)
	var salvo := Progresso.carregar(e.arquivo_progresso)
	_exigir(salvo.historia == t.memoria, "memória divergente")
	var caminho := ProjectSettings.globalize_path(e.arquivo_progresso)
	e.queue_free()
	await process_frame
	DirAccess.remove_absolute(caminho)
	await create_timer(0.5).timeout
	print("seed=%d passos=%d recompensas=%d falhas=%d" % [rng.seed, passo, premios.size(), erros])
	quit(int(erros > 0))


func _esbarro() -> void:
	var npc := Pinguim.new()
	var jogador := Pinguim.new()
	root.add_child(npc)
	root.add_child(jogador)
	var eixo := Vector2.RIGHT.rotated(rng.randi_range(0, 3) * PI / 2).round()
	# Uma pequena interpenetração ao retomar a cena não pode arrastar o morador.
	jogador.position = -eixo * (15 if eixo.x else 9)
	jogador.entrada = eixo
	jogador.correndo = true
	for i in 60:
		await physics_frame
	_exigir(npc.position == Vector2.ZERO, "NPC deslocado %s" % npc.position)
	_exigir(jogador.position.dot(eixo) < -8, "atravessou o NPC")
	npc.entrada = eixo
	await physics_frame
	await physics_frame
	_exigir(npc.position.dot(eixo) > 0, "rota bloqueada")
	npc.queue_free()
	jogador.queue_free()
	await process_frame


func _registrar(tipo: StringName, id: String, _valor: Variant) -> void:
	if tipo == &"RewardGranted":
		_exigir(not premios.has(id), "recompensa repetida " + id)
		premios[id] = true


func _ruido(t: Teatro) -> void:
	var leitura := {"objetivos": [true, true, true, false, false], "sondas": {"turno": true}}
	t.mundo.brain.projetar("first-boot", leitura)
	await process_frame
	_exigir(t.cena == "kernel.lume", "chamado ausente")
	t.avancar(true)
	t.mundo.brain.projetar("first-boot", leitura)
	await process_frame
	_exigir(t.cena.is_empty(), "leitura repetida reabriu diálogo cancelado")
	t.interagir("Kernel")
	_exigir(t.cena == "kernel.lume", "retomar com Kernel")
	t.avancar(true)
	leitura.sondas = null
	t.mundo.brain.projetar("first-boot", leitura)
	_exigir(not t.oficina.chamada, "sonda inválida")
	t.invalidar()
	_exigir(not t.oficina.chamada and t.fila.is_empty(), "chamado fantasma")


func _passeio(t: Teatro) -> void:
	var e := t.mundo
	var radio := e._radio.observador.equipamento
	var nomes := ["Vera", "Pax", "Mira", "Nix", "Kernel", "TUX-01"]
	for i in 240:
		passo = i + 1
		var acao := rng.randi_range(0, 9)
		historico.append("%d/%s" % [acao, t.cena])
		if historico.size() > 8:
			historico.remove_at(0)
		if acao < 3:
			radio.observar(acao != 0, acao == 2)
		elif acao == 3:
			radio.definir(EstadoEquipamento.Estado.DESCONHECIDO)
			t.invalidar()
		elif acao == 4:
			t.mundo.brain.projetar("first-boot", {"objetivos": [true, true, true, true, rng.randf() > 0.5]})
		elif t.cena.is_empty():
			var id: String = nomes[rng.randi_range(0, nomes.size() - 1)]
			e.jogador.position = t.elenco[id].position + Vector2.DOWN * 12
			e.interagir()
		else:
			if acao == 5:
				t.escolher(1)
			t.avancar(acao == 6)
		if e.roteador.no_terminal():
			e.sair_do_terminal()
		await process_frame
		_exigir(not t.fila.has("retorno") or radio.estado == EstadoEquipamento.Estado.OPERACIONAL, "retorno obsoleto")
		_exigir(t.cena.is_empty() == e.jogador.controlado, "controle e diálogo divergem")
		_exigir(not t.fila.has(t.cena), "cena duplicada")
		_exigir(t.luz == 1 or not t.fila.has("sinal"), "reparo obsoleto")
