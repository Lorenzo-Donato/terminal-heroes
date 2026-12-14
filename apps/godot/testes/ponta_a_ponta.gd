extends SceneTree
## Ponta a ponta: Godot → labd servir → Podman → bash no laboratório → libghostty-vt → grade na tela.
## Depois, a Permission Gate (M5): resolve a missão no terminal e o labd confere de fora que ela
## ficou completa; reiniciar volta ao começo. Por fim, abre os dois PCs da Revisão em Dupla.
## Precisa do labd compilado com TH_GHOSTTY=ON (TH_LABD aponta para ele) e do Podman.
## godot --headless --path apps/godot --script res://testes/ponta_a_ponta.gd

const PRAZO_SEGUNDOS := 200.0

var _terminal: TerminalVivo
var _etapa := -1
var _tempo := 0.0
var _falha := ""
var _contexto := {}
var _validacao := {}
var _encerradas := 0
var _arquivo_dupla := ""
var _pasta_saves := ""
var _checkpoint := ""


func _initialize() -> void:
	if OS.get_cmdline_user_args().has("dupla"):
		_etapa = 14
		_testar_dupla.call_deferred()
		return
	if OS.get_cmdline_user_args().has("vigia"):
		_etapa = 14
		_testar_vigia.call_deferred()
		return
	if OS.get_cmdline_user_args().has("descarte"):
		_etapa = 14
		_testar_so_descarte.call_deferred()
		return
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
		if _etapa == 14:
			return _terminar(false, "prazo esgotado na estação: " + _checkpoint)
		return _terminar(false, "prazo esgotado na etapa %d; tela:\n%s" % [_etapa, _terminal.texto_visivel()])
	if _etapa == 14:
		return false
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
				_etapa = 14
				_tempo = 0.0
				_testar_dupla.call_deferred()
	return false


## Exercita os dois PTYs na estação, inclusive com respostas chegando à bancada escondida.
func _testar_dupla() -> void:
	if _terminal != null:
		_terminal.liberar_sessao()
		_terminal.queue_free()
	var e: Estacao = preload("res://cenas/estacao.tscn").instantiate()
	_pasta_saves = "user://ponta-a-ponta-dupla-%d" % OS.get_process_id()
	_arquivo_dupla = Saves.novo(1, _pasta_saves)
	e.arquivo_progresso = _arquivo_dupla
	e.teclado_move_jogador = false
	root.add_child(e)
	var origem_aurora := e.aurora.position
	e.jogador.position = origem_aurora
	if e.interagir() != "aurora":
		_terminar(false, "a conversa deve iniciar o diagnóstico de Aurora")
		return
	e.fechar_fala()
	e.jogador.position = Estacao.centro(e.mapa.inicio)
	e.abrir_terminal(Estacao.REVISAO, "pc-edicao")
	var edicao := e.terminal
	edicao.falha.connect(func(motivo: String) -> void: _falha = motivo)
	e.sair_do_terminal()
	e.abrir_terminal(Estacao.REVISAO, "pc-revisao")
	var revisao := e.terminal
	revisao.falha.connect(func(motivo: String) -> void: _falha = motivo)
	if not await _esperar(func() -> bool: return edicao.sessao > 0 and revisao.sessao > 0, "abrir os dois PTYs"):
		return
	if edicao.sessao == revisao.sessao or edicao.cliente != revisao.cliente:
		_terminar(false, "as bancadas precisam de PTYs distintos no mesmo cliente")
		return
	if not e.objetivo.titulo.text.contains("Revisão · visitante"):
		_terminar(false, "o painel da revisão não mostra o perfil visitante")
		return
	if not await _esperar(func() -> bool: return e._aurora_brain.estado == AuroraBrain.Estado.AMOSTRA,
			"Aurora caminha até a bancada e confirma a amostra no Podman"):
		return
	if e.aurora.position.distance_to(origem_aurora) <= 1.0 or e.progresso.completa(Estacao.REVISAO):
		_terminar(false, "o diagnóstico da Aurora deve exigir deslocamento e deixar a entrega com o jogador")
		return

	if await _editar_e_revisar(e, edicao, revisao):
		await _reabrir_e_reiniciar(e, edicao, revisao)


func _editar_e_revisar(e: Estacao, edicao: TerminalVivo, revisao: TerminalVivo) -> bool:
	e.sair_do_terminal()
	e.abrir_terminal(Estacao.REVISAO, "pc-edicao")
	var sessao_edicao := edicao.sessao
	if e.terminal != edicao or not e.objetivo.titulo.text.contains("Edição · penguin"):
		_terminar(false, "ao voltar à edição, seu PTY e contexto devem ser preservados")
		return false
	e.alternar_terminal()
	# Comandos longos quebram na grade. Comece o marcador numa linha própria em qualquer largura.
	_digitar_em(edicao, "test \"$(id -un)\" = penguin && cd /srv/antenas && " +
		"! touch revisao/tentativa 2>/dev/null && cp listar.sh entrega/ && " +
		"sed -i s/pendente/ativa/ entrega/listar.sh && printf '\\n%s\\n' EDICAO-$((6*7))")
	if not await _esperar(func() -> bool: return edicao.texto_visivel().split("\n").has("EDICAO-42"),
			"conta, permissões e script corrigido", edicao.texto_visivel):
		return false
	edicao.validar()
	if not await _esperar(func() -> bool: return e.objetivo.lista.text.count("✓") == 1, "validação parcial"):
		return false
	if e.progresso.completa(Estacao.REVISAO):
		_terminar(false, "a edição sozinha completou a missão")
		return false
	if e._aurora_brain.estado != AuroraBrain.Estado.ENTREGA:
		_terminar(false, "Aurora deve reconhecer a validação do script e orientar a revisão")
		return false

	e.sair_do_terminal()
	e.abrir_terminal(Estacao.REVISAO, "pc-revisao")
	e.alternar_terminal()
	if e.terminal != revisao:
		_terminar(false, "a troca abriu outro PTY no PC de Revisão")
		return false
	_digitar_em(revisao, "test \"$(id -un)\" = visitante && cd /srv/antenas && " +
		"! touch entrega/tentativa 2>/dev/null && sh entrega/listar.sh > revisao/relatorio.txt && printf '\\n%s\\n' REVISAO-$((6*7))")
	if not await _esperar(func() -> bool: return revisao.texto_visivel().split("\n").has("REVISAO-42"),
			"conta, permissões e relatório de revisão", revisao.texto_visivel):
		return false
	revisao.validar()
	e.sair_do_terminal()
	e.abrir_terminal(Estacao.REVISAO, "pc-edicao")
	if not await _esperar(func() -> bool: return e.progresso.completa(Estacao.REVISAO),
			"concluir com o PC de Revisão escondido", func() -> String: return e._comemorar.text, 65000):
		return false
	if edicao.sessao != sessao_edicao or not edicao.texto_visivel().contains("EDICAO-42") or not Progresso.carregar(_arquivo_dupla).completa(Estacao.REVISAO):
		_terminar(false, "o PTY de edição perdeu a saída ou a conquista não foi salva")
		return false
	return true


func _reabrir_e_reiniciar(e: Estacao, edicao: TerminalVivo, revisao: TerminalVivo) -> void:
	var sessao_edicao := edicao.sessao
	e.sair_do_terminal()
	e.abrir_terminal(Estacao.REVISAO, "pc-revisao")
	var sessao_revisao := revisao.sessao
	_digitar_em(revisao, "exit")
	if not await _esperar(func() -> bool: return e.terminal == null, "encerrar só o PTY de Revisão"):
		return
	e.abrir_terminal(Estacao.REVISAO, "pc-revisao")
	var reaberta := e.terminal
	reaberta.falha.connect(func(motivo: String) -> void: _falha = motivo)
	if not await _esperar(func() -> bool: return reaberta.sessao > sessao_revisao, "reabrir o PTY de Revisão"):
		return
	e.alternar_terminal()
	_digitar_em(reaberta, "test -s /srv/antenas/revisao/relatorio.txt && printf '\\n%s\\n' REABERTO-$((6*7))")
	if not await _esperar(func() -> bool: return reaberta.texto_visivel().split("\n").has("REABERTO-42"), "ler o relatório no PTY reaberto"):
		return
	var encerrados: Array[String] = []
	edicao.sessao_encerrada.connect(func(_codigo: int) -> void: encerrados.append("pc-edicao"))
	reaberta.sessao_encerrada.connect(func(_codigo: int) -> void: encerrados.append("pc-revisao"))
	e.reiniciar_missao()
	if not await _esperar(func() -> bool: return encerrados.size() == 2 and e._reiniciando.is_empty(), "reiniciar o laboratório das duas bancadas"):
		return
	if Progresso.carregar(_arquivo_dupla).completa(Estacao.REVISAO) or e.missao_atual() != Campanha.MISSOES[0]:
		_terminar(false, "o reinício deve remover a conquista da dupla e preservar a campanha")
		return
	e.abrir_terminal(Estacao.REVISAO, "pc-edicao")
	var nova_edicao := e.terminal
	if not await _esperar(func() -> bool: return nova_edicao.sessao > sessao_edicao, "abrir a edição reiniciada"):
		return
	e.alternar_terminal()
	_digitar_em(nova_edicao, "cd /srv/antenas && test ! -e entrega/listar.sh && " +
		"test ! -e revisao/relatorio.txt && printf '\\n%s\\n' LIMPO-$((6*7))")
	if not await _esperar(func() -> bool: return nova_edicao.texto_visivel().split("\n").has("LIMPO-42"), "confirmar que o reinício removeu as duas entregas"):
		return
	await _testar_radio(e)


func _testar_radio(e: Estacao) -> void:
	const ESTADO := EstadoEquipamento.Estado
	_tempo = 0.0
	e.sair_do_terminal()
	e.abrir_terminal(ObservadorRadio.MISSAO)
	var t := e.terminal
	var equipamento := e._radio.observador.equipamento
	var houve_recuperacao: Array[bool] = []
	equipamento.mudou.connect(func(_antes: int, atual: int) -> void:
		if atual == ESTADO.EM_RECUPERACAO:
			houve_recuperacao.append(true))
	if not await _esperar(func() -> bool: return equipamento.estado == ESTADO.INOPERANTE, "observar o rádio fora do ar",
			func() -> String: return "estado=%s, PTY=%d" % [equipamento.estado, t.sessao], 55000):
		return
	_digitar_em(t, "sed -i -e 's/142[.]80/147.30/' -e 's/potencia=alta/potencia=baixa/' ~/radio/radio.conf")
	e.sair_do_terminal()
	if not await _esperar(func() -> bool: return equipamento.estado == ESTADO.DEGRADADO,
			"observar portadora com configuração parcial", Callable(), 55000):
		return
	e.abrir_terminal(ObservadorRadio.MISSAO)
	_digitar_em(t, "grep ' ERRO ' /srv/radio/registro.log > ~/erros.log; wc -l < ~/erros.log > ~/total.txt; " +
		"echo norte > ~/antena.txt; sed -i 's/potencia=baixa/potencia=alta/' ~/radio/radio.conf")
	e.sair_do_terminal()
	if not await _esperar(func() -> bool: return equipamento.estado == ESTADO.OPERACIONAL,
			"confirmar o reparo fora do terminal", Callable(), 55000):
		return
	if not await _esperar(func() -> bool: return e.progresso.completa(ObservadorRadio.MISSAO),
			"gravar o checkpoint e a conquista do rádio", func() -> String: return e._comemorar.text, 90000):
		return
	e.abrir_terminal(ObservadorRadio.MISSAO)
	_digitar_em(t, "sed -i 's/147[.]30/142.80/' ~/radio/radio.conf; exit")
	if not await _esperar(func() -> bool: return e.terminal == null and equipamento.estado == ESTADO.INOPERANTE,
			"observar a recaída depois do exit"):
		return
	if houve_recuperacao.size() != 1 or not Progresso.carregar(_arquivo_dupla).completa(ObservadorRadio.MISSAO):
		_terminar(false, "a recaída precisa preservar a conquista e o reparo deve ter uma única recuperação")
		return
	await _testar_descarte(e)


func _testar_descarte(e: Estacao) -> void:
	var campanha := e.progresso.campanha
	var fila := DescarteCampanhas.new()
	fila.pasta_saves = _pasta_saves
	# O labd da estação mantém a trava mesmo após exit do PTY.
	if not Saves.apagar(1, _pasta_saves):
		_terminar(false, "não conseguiu apagar o save descartável")
		return
	root.add_child(fila)
	await process_frame
	if not await _esperar(func() -> bool: return fila._atual == campanha and fila._pid == -1,
			"primeira tentativa com a campanha em uso"):
		return
	if not DescarteCampanhas.pendentes(_pasta_saves).has(campanha):
		_terminar(false, "descarte da campanha em uso não pode ser confirmado")
		return
	var pid_labd := e._cliente_labd._pid
	e.queue_free()
	await process_frame
	if not await _esperar(func() -> bool: return not OS.is_process_running(pid_labd), "fechar o labd após terminar o autosave"):
		return
	fila.solicitar_tentativa()
	if not await _esperar(func() -> bool: return DescarteCampanhas.pendentes(_pasta_saves).is_empty(),
			"descartar a campanha após fechar o labd"):
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_pasta_saves.path_join(DescarteCampanhas.PASTA_FILA)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_pasta_saves))
	var resumo := "fila de descarte com campanha ocupada e depois encerrada"
	if OS.get_cmdline_user_args().has("vigia"):
		resumo = "A Vigília da Mina, processo, checkpoint e " + resumo
	elif OS.get_cmdline_user_args().has("dupla"):
		resumo = "Revisão em Dupla, rádio e " + resumo
	elif not OS.get_cmdline_user_args().has("descarte"):
		resumo = "Treino, Permission Gate, Revisão em Dupla, rádio e " + resumo
	_terminar(true, resumo)


func _testar_vigia() -> void:
	_pasta_saves = "user://ponta-a-ponta-vigia-%d" % OS.get_process_id()
	_arquivo_dupla = Saves.novo(1, _pasta_saves)
	var e := Estacao.new()
	e.arquivo_progresso = _arquivo_dupla
	root.add_child(e)
	e.teatro = Teatro.new()
	e.teatro.instalar(e)
	await e.teatro.rota.viajar(TurnoPolar.MINA)
	e.teatro.avancar()
	e.teatro.avancar()
	var t := e.terminal
	var turno := e.teatro.rota.turno
	t.falha.connect(func(motivo: String) -> void: _falha = motivo)
	if not await _esperar(func() -> bool: return t.sessao > 0 and turno.frio(), "abrir o CRT da mina"):
		return
	_digitar_em(t, "ps -p $$ -o comm= > ~/shell.txt")
	_digitar_em(t, "sleep 600 &")
	if not await _esperar(turno.quente, "partida real do vigia", t.texto_visivel):
		return
	_digitar_em(t, "ps -p $! -o args= > ~/vigia.txt")
	if not await _esperar(func() -> bool: return e.progresso.completa(Campanha.VIGIA),
			"restaurar e conferir o relatório na cópia", t.texto_visivel, 60000):
		return
	e.sair_do_terminal()
	if not await _esperar(func() -> bool: return e.teatro.cena == "mina.calor", "cena de calor na mina"):
		return
	e.teatro.avancar()
	e.teatro.avancar()
	if not await _esperar(func() -> bool: return e.teatro.cena == Campanha.VIGIA, "cena de conclusão da Vigília"):
		return
	e.teatro.avancar()
	e.teatro.avancar()
	if turno.mina.temperatura != InteriorPolar.TEMPERATURA_QUENTE:
		_terminar(false, "a mina não refletiu o calor operacional")
		return
	e.abrir_terminal(Campanha.VIGIA, "pc-mina")
	_digitar_em(t, "kill $!")
	if not await _esperar(turno.frio, "esfriar a mina", t.texto_visivel):
		return
	if not Progresso.carregar(_arquivo_dupla).completa(Campanha.VIGIA):
		_terminar(false, "a conquista sumiu ao encerrar o processo")
		return
	if turno.mina.temperatura != InteriorPolar.TEMPERATURA_FRIA or not e.teatro.fila.has("mina.queda"):
		_terminar(false, "a queda não atualizou o conforto ou a reação")
		return
	e.sair_do_terminal()
	if not await _esperar(func() -> bool: return e.teatro.cena == "mina.queda", "cena de queda na mina"):
		return
	e.teatro.avancar()
	e.teatro.avancar()
	e.abrir_terminal(Campanha.VIGIA, "pc-mina")
	_digitar_em(t, "sleep 600 &")
	if await _esperar(turno.quente, "religar depois do checkpoint"):
		if not e.teatro.fila.is_empty() or turno.mina.temperatura != InteriorPolar.TEMPERATURA_QUENTE:
			_terminar(false, "religar repetiu cena ou não restaurou o conforto")
			return
		await _testar_descarte(e)


func _testar_so_descarte() -> void:
	var e: Estacao = preload("res://cenas/estacao.tscn").instantiate()
	_pasta_saves = "user://ponta-a-ponta-descarte-%d" % OS.get_process_id()
	_arquivo_dupla = Saves.novo(1, _pasta_saves)
	e.arquivo_progresso = _arquivo_dupla
	root.add_child(e)
	e.abrir_terminal("who-am-i")
	if await _esperar(func() -> bool: return e.terminal != null and e.terminal.sessao > 0, "abrir o laboratório descartável"):
		await _testar_descarte(e)


func _esperar(condicao: Callable, descricao: String, diagnostico := Callable(), prazo_ms := 30000) -> bool:
	_checkpoint = descricao
	var limite := Time.get_ticks_msec() + prazo_ms
	while not condicao.call():
		if Time.get_ticks_msec() > limite:
			if diagnostico.is_valid():
				descricao += "\n" + str(diagnostico.call())
			_terminar(false, "prazo esgotado: " + descricao)
			return false
		await process_frame
	return true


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
	_digitar_em(_terminal, linha)


func _digitar_em(t: TerminalVivo, linha: String) -> void:
	t.cliente.enviar({"tipo": "teclar", "sessao": t.sessao, "texto": linha})
	t.cliente.enviar({"tipo": "teclar", "sessao": t.sessao, "tecla": "Enter", "modificadores": []})


func _terminar(sucesso: bool, mensagem: String) -> bool:
	if not _arquivo_dupla.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_arquivo_dupla))
	if sucesso:
		print("ponta_a_ponta: ", mensagem)
	else:
		printerr("FALHOU: ", mensagem)
	quit(0 if sucesso else 1)
	return true
