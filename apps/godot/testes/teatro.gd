extends SceneTree
## Exercita a estação real com respostas determinísticas de laboratório e save isolado.

var falhas := 0
var eventos: Array[StringName] = []


func _initialize() -> void:
	_executar.call_deferred()


func conferir(ok: bool, descricao: String) -> void:
	if not ok:
		falhas += 1
		printerr("FALHOU: ", descricao)


func _executar() -> void:
	for idioma in ["pt", "en"]:
		Configuracoes.idioma_ativo = idioma
		for linhas: Array in Roteiro.CENAS.values():
			for linha in linhas:
				conferir(not CatalogoIdiomas.texto(idioma, "teatro", linha[1], "").is_empty(), "fala " + linha[1])
		await _jogar(idioma)
	await create_timer(0.3).timeout
	print("teatro: %d falhas" % falhas)
	quit(int(falhas > 0))


func _jogar(idioma: String) -> void:
	var legado := Progresso._ler_historia({"completas": ["who-am-i"]})
	conferir(legado.has("who-am-i") and not legado.has("Vera"), "migração sem escolhas inventadas")
	var arquivo := "user://teste-teatro-%d-%s.json" % [OS.get_process_id(), idioma]
	var e := Estacao.new()
	e.arquivo_progresso = arquivo
	e.conectar_terminal = false
	root.add_child(e)
	e.progresso.ativar_tutorial(true)
	var t := Teatro.new()
	e.teatro = t
	eventos.clear()
	t.evento.connect(func(tipo: StringName, _id: String, _valor: Variant) -> void: eventos.append(tipo))
	t.instalar(e)
	await process_frame
	conferir(t.cena == "Bootstead" and not e.jogador.controlado, "abertura controla a câmera")
	conferir(t.elenco.size() == 10, "nove personagens e Aurora")
	var inicio := e.jogador.position
	e.jogador.position = t.oficina.position + Vector2(-20, 34)
	conferir(e.interativo_perto().get("nome") == "crt", "bancada livre para interação")
	e.jogador.position = inicio
	conferir(e.fala_visivel().contains("Bootstead"), "primeira fala")
	for i in Roteiro.CENAS.Bootstead.size():
		e.fechar_fala()
	conferir(e.roteador.no_terminal() and e.terminal.missao == "first-boot", "Kernel abre o CRT")
	var terminal := e.terminal
	terminal.missao_aberta.emit({"objetivos": ["a", "b", "c", "d", "e"], "validavel": true})
	_dica_compartilhada(e, t)
	var leitura := {"missao": "first-boot", "objetivos": [true, true, true, true, false], "completa": false}
	terminal.validacao.emit(leitura)
	conferir(t.luz == 0, "boletim pendente")
	conferir(not e.objetivo.intro.text.contains(Roteiro.rota(t.memoria)), "prólogo sem boletim de outra missão")
	leitura.objetivos[4] = true
	terminal.validacao.emit(leitura)
	terminal.validacao.emit(leitura)
	conferir(t.oficina.halo.visible and t.luz == 1 and t.fila.size() == 1 and t.cena.is_empty(), "reparo único sem roubar o foco")
	conferir(not e.progresso.completa("first-boot"), "o reparo aguarda checkpoint")
	leitura.observados = [true, true, true, true, false]
	terminal.validacao.emit(leitura)
	conferir(not t.oficina.halo.visible and t.luz == -1 and not t.fila.has("sinal"), "leitura inconclusiva invalida o reparo")
	leitura.erase("observados")
	leitura.completa = true
	terminal.validacao.emit(leitura)
	e.alternar_terminal()
	e.abrir_proxima_atividade()
	conferir(t.cena == "sinal", "começa a cena de reparo")
	for i in 3:
		e.fechar_fala()
	conferir(e.terminal.missao == "who-am-i" and e.roteador.atual == RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA, "retoma tela cheia")
	e.sair_do_terminal()
	conferir(e.jogador.controlado and t.camera.offset == Vector2.ZERO, "devolve controle")
	_credencial(e, t)
	_indice(e, t)
	_oficina(t, arquivo)
	t.interagir("TUX-01")
	t.escolher(-1)
	t.avancar()
	conferir(t.cena == "aula.servidor", "TUX oferece aula escolhida")
	t.avancar(true)
	_carta(e, t, idioma)
	await _revisao(e, t, idioma)
	await _campanha(e, t, idioma, arquivo)
	_escuta(t, idioma)
	await _exploracao_fisica(e, t)
	await _ilhas(e, t)
	var sul := e.terminal
	e.abrir_terminal(Campanha.VIGIA, "pc-mina")
	conferir(e.terminal == sul and e.brain.bancadas.size() == 4, "limite preserva os quatro PTYs")
	sul.sessao_encerrada.emit(0) # exit no Sul libera a quarta bancada
	await _turno(e, t, arquivo)
	e.queue_free()
	await process_frame
	await _reabrir_vigia(arquivo)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(arquivo))


func _campanha(e: Estacao, t: Teatro, idioma: String, arquivo: String) -> void:
	for id in Campanha.MISSOES:
		e.concluir_missao(id)
		await process_frame
		conferir(t.cena == id, "cena da campanha " + id)
		for linha in Roteiro.CENAS[id]:
			conferir(not e.fala_visivel().is_empty(), "fala localizada")
			if id == "silent-radio" and idioma == "en":
				t.escolher(1)
			t.avancar()
		if id == Campanha.MANUAL:
			t.invalidar(id)
			conferir(t.indice_mira.visible and t.indice_mira.text == Roteiro.fala("indice.arquivado"), "arquivo histórico independe da sessão")
		if id == Campanha.IDENTIDADE:
			var salvo := Progresso.carregar(arquivo)
			conferir(salvo.completa(id) and e.fala_do_npc().contains(Roteiro.fala("credencial.arquivo")), "registro lembra a identidade e indica a biblioteca")
		if id == "silent-radio":
			conferir(t.cena == ("registro.Mira" if idioma == "en" else "registro.Sudo"), "escolha após o rádio")
			t.avancar()
	conferir(e.porta_aberta and eventos.has(&"LocationUnlocked"), "o portão responde ao progresso")


func _carta(e: Estacao, t: Teatro, idioma: String) -> void:
	e.jogador.position = t.elenco.Vera.position
	conferir(e.interagir() == "Vera", "encontro no mapa")
	t.avancar(true)
	conferir(not t.memoria.has("Vera"), "cancelar não decide")
	t.interagir("Vera")
	var guia := "Pax" if idioma == "en" else "Mira"
	if guia == "Pax":
		t.escolher(1)
	t.avancar()
	conferir(t.memoria.get("Vera") == guia, "rota escolhida")
	t.interagir(guia)
	t.avancar()
	conferir(not t._trajeto.is_empty(), "guia encontra rota até Nix")
	for i in 2:
		t.interagir("Nix")
		t.avancar()
		t.avancar()
	conferir(eventos.count(&"HistoricalArtifactDiscovered") == 2, "um disquete e uma carta sem duplicação")
	var salvo := Progresso.carregar(e.arquivo_progresso)
	conferir(salvo.historia.get("carta") == "Nix" and salvo.historia.get("Vera") == guia, "decisão e vínculo persistem")


func _revisao(e: Estacao, t: Teatro, idioma: String) -> void:
	t.interagir("Iris")
	t.escolher(1)
	t.avancar()
	conferir(e.terminal.identidade == "pc-revisao", "Iris abre a bancada solicitada")
	e._radio.observador.equipamento.definir(EstadoEquipamento.Estado.INOPERANTE)
	e._radio.observador.equipamento.definir(EstadoEquipamento.Estado.OPERACIONAL)
	conferir(t.fila.has("retorno"), "restauração observada pelo teatro")
	e._radio.observador.equipamento.definir(EstadoEquipamento.Estado.DESCONHECIDO)
	conferir(not t.fila.has("retorno"), "descarta reação de rádio obsoleta")
	e._aurora_brain.estado = AuroraBrain.Estado.ENTREGA
	conferir(t.fila.has("amostra") and e.roteador.no_terminal(), "a amostra da Aurora espera a exploração")
	e.sair_do_terminal()
	e.concluir_missao(Campanha.REVISAO)
	await process_frame
	t.avancar()
	conferir(t.cena == "vigilia", "a carta e o relatório desbloqueiam a decisão")
	if idioma == "en":
		t.escolher(1)
	t.avancar()
	conferir(t.cena == ("chave.Iris" if idioma == "en" else "chave.Nix"), "reação do guardião da chave")
	t.avancar(true)
	conferir(Roteiro.diario(t.memoria, true).contains(t.memoria.vigilia), "diário guarda a chave")

func _turno(e: Estacao, t: Teatro, arquivo: String) -> void:
	var turno := t.rota.turno
	var pista := PrimeirosPassos.diagnostico(2, {"arquivo-2": true, "leitura-2": true})
	conferir(pista.contains("ls -1 boletim.txt mapa.txt"), "recuperar a lista quando há arquivos extras")
	var inicio := e.jogador.position
	await t.rota.viajar(TurnoPolar.TABERNA)
	conferir(t.rota.no_refugio() and not e.objetivo.visible, "taberna sem painel sobreposto")
	conferir(turno.dupla.Bruma.local != turno.dupla.Sol.local, "manhã em postos distintos")
	conferir(turno.mina.temperatura == InteriorPolar.TEMPERATURA_INCERTA and not turno.mina.chaleira, "mina começa sem leitura nem chaleira")
	conferir(turno.mina.y_sort_enabled and turno.mina.destaque is Objeto and turno.taberna.destaque is Objeto, "mobília padronizada com ordenação por Y")
	t.interagir("quadro-taberna")
	conferir(t.cena == "mina.quadro", "quadro da taberna é interativo")
	t.avancar()
	conferir(Roteiro.diario(t.memoria, true).contains(Roteiro.fala("mina.quadro.diario")), "quadro da taberna entra no diário")
	t.interagir("Bruma")
	conferir(e.fala_visivel() == Roteiro.fala("mina.bruma.incerta"), "Bruma distingue estado desconhecido")
	t.avancar(true)
	await t.rota.viajar(TurnoPolar.MINA)
	conferir(t.cena == "mina.chegada", "Sol e Kernel apresentam a mina")
	t.escolher(1)
	t.avancar()
	t.escolher(1)
	t.avancar()
	conferir(e.roteador.movimento_livre(), "exploração livre antes de abrir o CRT")
	t.interagir("aquecedor-mina")
	conferir(e.fala_visivel() == Roteiro.fala("mina.manometro.incerto"), "manômetro distingue estado desconhecido")
	e.fechar_fala()
	t.interagir("Sol")
	conferir(e.fala_visivel() == Roteiro.fala("mina.sol.incerta"), "Sol distingue estado desconhecido")
	t.avancar(true)
	turno._conversar(2.0, true)
	conferir(turno.dupla.Sol.nome.text == "Sol", "sem arrepio antes da leitura")
	conferir(e.interagir() == "pc-mina" and e.roteador.no_terminal() and e.terminal.missao == Campanha.VIGIA, "E abre o CRT da mina")
	var pc := e.terminal
	pc.missao_aberta.emit({"objetivos": ["shell", "vigia"], "dicas": ["a", "b", "c", "d"], "validavel": true})
	var leitura := {"missao": Campanha.VIGIA, "objetivos": [true, false], "completa": false, "sondas": {"aceso": false}}
	pc.validacao.emit(leitura)
	conferir(turno.frio() and turno.mina.temperatura == InteriorPolar.TEMPERATURA_FRIA and t.fila.is_empty(), "primeira leitura fria não agenda queda")
	conferir(e.objetivo.atual.text.contains("sleep 600"), "diagnóstico orienta o próximo comando")
	e.sair_do_terminal()
	t.interagir("Sol")
	conferir(e.fala_visivel() == Roteiro.fala("mina.fria"), "Sol explica o frio antes da conquista")
	t.avancar(true)
	turno.dupla.Sol.ator.entrada = Vector2.ZERO
	turno._conversar(2.0, true)
	conferir(turno.dupla.Sol.nome.text == Roteiro.fala("mina.arrepio"), "Sol reage ao frio na mina")
	e.abrir_terminal(Campanha.VIGIA, "pc-mina")
	await _ciclo_aquecedor(e, t, pc, leitura)
	await _noite_e_cha(e, t, inicio, arquivo)


func _ciclo_aquecedor(e: Estacao, t: Teatro, pc: TerminalVivo, leitura: Dictionary) -> void:
	var turno := t.rota.turno
	leitura.sondas.aceso = true
	pc.validacao.emit(leitura)
	pc.validacao.emit(leitura)
	conferir(turno.mina.calor and turno.mina.temperatura == InteriorPolar.TEMPERATURA_QUENTE and t.fila.count("mina.calor") == 1, "aquece uma vez sem tomar foco")
	leitura.sondas.clear()
	pc.validacao.emit(leitura)
	conferir(not turno.quente() and not turno.frio() and turno.mina.temperatura == InteriorPolar.TEMPERATURA_INCERTA and t.fila.is_empty(), "leitura incerta cancela a reação")
	leitura.sondas.aceso = true
	leitura.objetivos[1] = true
	leitura.checkpoint_pendente = true
	pc.validacao.emit(leitura)
	conferir(not e.progresso.completa(Campanha.VIGIA), "relatório aguarda checkpoint")
	leitura.erase("checkpoint_pendente")
	leitura.completa = true
	pc.validacao.emit(leitura)
	e.sair_do_terminal()
	await process_frame
	conferir(t.cena == "mina.calor", "cena de calor abre na exploração")
	t.avancar()
	t.avancar()
	conferir(t.cena == Campanha.VIGIA, "relatório volta ao teatro")
	t.avancar()
	t.avancar()
	conferir(turno._destino("Bruma") == TurnoPolar.MINA and turno.fala_atual("mina.volta") == Roteiro.fala("mina.bruma.caminho"), "Bruma sai da taberna ao aquecer")
	turno.dupla.Bruma.local = TurnoPolar.MINA
	turno.dupla.Bruma.ator.position = turno._posto("Bruma", TurnoPolar.MINA)
	turno.dupla.Bruma.ator.entrada = Vector2.ZERO
	turno.dupla.Sol.ator.position = turno._posto("Sol", TurnoPolar.MINA)
	turno.dupla.Sol.ator.entrada = Vector2.ZERO
	turno._sincronizar_conforto()
	conferir(turno.chaleira_na_mina() and turno.mina.chaleira and t.faixa.text.contains(Roteiro.fala("mina.aceso.chaleira")), "chaleira aparece quando Bruma chega à mina quente")
	turno._conversar(2.0, true)
	conferir(turno.dupla.Bruma.nome.text == Roteiro.fala("mina.chaleira"), "conversa ambiente de calor na mina")
	turno._conversar(4.0, true)
	conferir(turno.dupla.Sol.nome.text == Roteiro.fala("mina.conforto"), "Sol responde ao conforto na mina")
	conferir(turno.fala_atual("mina.fria") == Roteiro.fala("mina.sol.quente") and turno.fala_atual("mina.volta") == Roteiro.fala("mina.bruma.mina"), "falas reconhecem a mina aquecida")
	conferir(e.interagir() == "pc-mina" and e.terminal == pc, "E retoma o processo sem abrir outra sessão")
	await _queda_e_restauracao(e, t, pc, leitura)


func _queda_e_restauracao(e: Estacao, t: Teatro, pc: TerminalVivo, leitura: Dictionary) -> void:
	var turno := t.rota.turno
	leitura.sondas.aceso = false
	pc.validacao.emit(leitura)
	conferir(turno.frio() and not turno.mina.chaleira and e.progresso.completa(Campanha.VIGIA) and t.fila.count("mina.queda") == 1, "queda apaga chaleira, conserva conquista e agenda reação única")
	leitura.sondas.aceso = true
	pc.validacao.emit(leitura)
	conferir(turno.quente() and t.fila.is_empty(), "religar antes de sair cancela queda e não repete calor")
	leitura.sondas.aceso = false
	pc.validacao.emit(leitura)
	pc.validacao.emit(leitura)
	conferir(t.fila.count("mina.queda") == 1, "validação repetida na queda não duplica cena")
	e.sair_do_terminal()
	await process_frame
	conferir(t.cena == "mina.queda", "cena de queda toca uma vez na exploração")
	t.avancar()
	t.avancar()
	conferir(turno._destino("Bruma") == TurnoPolar.TABERNA, "Bruma volta para a taberna quando esfria")
	turno.dupla.Bruma.local = TurnoPolar.TABERNA
	turno.dupla.Bruma.ator.position = turno._posto("Bruma", TurnoPolar.TABERNA)
	t.interagir("Sol")
	conferir(e.fala_visivel() == Roteiro.fala("mina.sol.reacender"), "Sol distingue conquista histórica de vigia parado")
	t.avancar(true)
	conferir(turno.fala_atual("mina.volta") == Roteiro.fala("mina.bruma.fria"), "Bruma explica o retorno à taberna após a queda")
	t.interagir("aquecedor-mina")
	conferir(e.fala_visivel() == Roteiro.fala("mina.manometro.frio_concluida"), "manômetro distingue conquista salva de vigia parado")
	e.fechar_fala()
	conferir(t.faixa.text.contains(Roteiro.fala("mina.apagado.concluida")), "HUD distingue conquista salva de vigia parado")
	leitura.sondas.aceso = true
	pc.validacao.emit(leitura)
	pc.validacao.emit(leitura)
	conferir(turno.quente() and t.fila.is_empty() and t.cena.is_empty(), "restaurar processo reaquece sem repetir cena")
	leitura.sondas.aceso = false
	pc.validacao.emit(leitura)
	conferir(turno.frio() and t.fila.is_empty(), "segunda queda não repete a cena")
	t.invalidar(Campanha.VIGIA)
	conferir(e.brain.objetivos(Campanha.VIGIA).is_empty() and not turno.frio() and turno.mina.temperatura == InteriorPolar.TEMPERATURA_INCERTA, "invalidação desliga a observação")


func _noite_e_cha(e: Estacao, t: Teatro, inicio: Vector2, arquivo: String) -> void:
	var turno := t.rota.turno
	await t.rota.viajar(0)
	conferir(inicio == e.jogador.position, "retorno exato à estação")
	e.progresso.minutos = 1430
	turno.avancar()
	conferir(turno.ceu.color != Color.WHITE and e.progresso.minutos == 1440, "meia-noite muda o dia")
	var sol: Pinguim = turno.dupla.Sol.ator
	sol.position = turno.bases[TurnoPolar.MINA] + TurnoPolar.PORTA + Vector2(22, 0)
	turno._andar("Sol", 0.1, true)
	conferir(turno.dupla.Sol.local == TurnoPolar.TABERNA, "Sol atravessa a escada à noite")
	turno._conversar(2, true)
	conferir(turno.dupla.Bruma.nome.text == Roteiro.fala("mina.Bruma"), "conversa ambiente sem tomar controle")
	await t.rota.viajar(TurnoPolar.TABERNA)
	t.interagir("Bruma")
	conferir(t.cena == "mina.cha", "visita abre chá com os dois")
	t.avancar()
	t.avancar()
	conferir(not e.progresso.compartilhar_cha(), "um presente por dia")
	await _ronda_taberna(e, t)
	await _pulso_gerador(e, t)
	var salvo := Progresso.carregar(arquivo)
	conferir(salvo.historia.has("mina.cha") and salvo.historia.has("mina.calor") and salvo.historia.has("mina.queda"), "memórias do turno registradas")
	conferir(salvo.amizade_mina == 1 and salvo.minutos >= 1440 and not salvo.compartilhar_cha(), "amizade e calendário no save")
	conferir(salvo.completa(Campanha.VIGIA) and salvo.historia.has(Campanha.VIGIA), "memória do turno no save")
	conferir(salvo.completa(Campanha.RONDA) and salvo.historia.has(Campanha.RONDA), "conquista da Ronda dos Logs no save")
	conferir(salvo.completa(Campanha.PULSO) and salvo.historia.has(Campanha.PULSO), "conquista do Pulso do Gerador no save")


func _ronda_taberna(e: Estacao, t: Teatro) -> void:
	var turno := t.rota.turno
	conferir(turno.crt_taberna != null and turno.boletim.estado == EstadoEquipamento.Estado.DESCONHECIDO, "taberna inicia com terminal de turnos e estado desconhecido")
	if e.brain.bancadas.has("pc-mina"):
		e.brain.bancadas["pc-mina"].terminal.sessao_encerrada.emit(0)
	t.interagir("pc-taberna")
	var pc := e.terminal
	conferir(pc != null and pc.missao == Campanha.RONDA and pc.identidade == "pc-taberna", "terminal da taberna abre A Ronda dos Logs")
	pc.missao_aberta.emit({"objetivos": ["alertas", "setores", "script"], "dicas": ["d1", "d2", "d3", "d4"], "validavel": true})
	pc.validacao.emit({"missao": Campanha.RONDA, "objetivos": [true, false, false], "completa": false, "sondas": {"ronda-ativa": false}})
	conferir(turno.boletim.inoperante() and t.faixa.text.contains(Roteiro.fala("ronda.hud.inoperante")), "ronda pendente atualiza equipamento e HUD")
	pc.validacao.emit({"missao": Campanha.RONDA, "objetivos": [true, true, true], "completa": true, "sondas": {"ronda-ativa": true}})
	conferir(turno.boletim.operacional() and e.progresso.completa(Campanha.RONDA), "ronda ativa acende o boletim da taberna")
	e.sair_do_terminal()
	await process_frame
	conferir(t.cena == Campanha.RONDA, "cena da Ronda dos Logs toca na taberna")
	t.avancar()
	t.avancar()
	conferir(turno.inspecionar_quadro().contains(Roteiro.fala("ronda.quadro.ativa")), "quadro reflete ronda operacional")
	pc.validacao.emit({"missao": Campanha.RONDA, "objetivos": [true, true, false], "completa": false, "sondas": {"ronda-ativa": false}})
	conferir(turno.boletim.inoperante() and e.progresso.completa(Campanha.RONDA), "degradação preserva conquista histórica da ronda")
	conferir(turno.inspecionar_quadro().contains(Roteiro.fala("ronda.quadro.inoperante_concluida")), "quadro distingue conquista salva de script inoperante")
	t.invalidar(Campanha.RONDA)
	conferir(turno.boletim.estado == EstadoEquipamento.Estado.DESCONHECIDO, "invalidação volta boletim da taberna para desconhecido")


func _pulso_gerador(e: Estacao, t: Teatro) -> void:
	var turno := t.rota.turno
	await t.rota.viajar(0)
	conferir(turno.crt_gerador != null and turno.gerador.estado == EstadoEquipamento.Estado.DESCONHECIDO, "sala do servidor possui terminal do gerador")
	if e.brain.bancadas.has("pc-taberna"):
		e.brain.bancadas["pc-taberna"].terminal.sessao_encerrada.emit(0)
	t.interagir("pc-gerador")
	var pc := e.terminal
	conferir(pc != null and pc.missao == Campanha.PULSO and pc.identidade == "pc-gerador", "terminal do gerador abre O Pulso do Gerador")
	pc.missao_aberta.emit({"objetivos": ["redirecionamento", "config", "servico"], "dicas": ["d1", "d2", "d3", "d4"], "validavel": true})
	pc.validacao.emit({"missao": Campanha.PULSO, "objetivos": [true, true, false], "completa": false, "sondas": {"pulso-ativo": false}})
	conferir(turno.gerador.inoperante() and t.faixa.text.contains(Roteiro.fala("pulso.hud.parado")), "gerador parado aparece no equipamento e HUD")
	pc.validacao.emit({"missao": Campanha.PULSO, "objetivos": [true, true, true], "completa": true, "sondas": {"pulso-ativo": true}})
	conferir(turno.gerador.operacional() and e.progresso.completa(Campanha.PULSO) and t.faixa.text.contains(Roteiro.fala("pulso.hud.ativo")), "gerador estável acende equipamento, HUD e conquista")
	e.sair_do_terminal()
	await process_frame
	conferir(t.cena == Campanha.PULSO, "cena do Pulso do Gerador toca na exploração")
	t.avancar()
	t.avancar()
	pc.validacao.emit({"missao": Campanha.PULSO, "objetivos": [true, true, false], "completa": false, "sondas": {"pulso-ativo": false}})
	conferir(turno.gerador.inoperante() and e.progresso.completa(Campanha.PULSO), "SIGTERM no gerador degrada ao vivo preservando conquista")
	t.invalidar(Campanha.PULSO)
	conferir(turno.gerador.estado == EstadoEquipamento.Estado.DESCONHECIDO, "invalidação limpa leitura viva do gerador")


func _reabrir_vigia(arquivo: String) -> void:
	var e := Estacao.new()
	e.arquivo_progresso = arquivo
	e.conectar_terminal = false
	root.add_child(e)
	var t := Teatro.new()
	e.teatro = t
	t.instalar(e)
	await process_frame
	conferir(e.progresso.completa(Campanha.VIGIA), "reabertura conserva conquista da Vigília")
	var turno := t.rota.turno
	conferir(not turno.quente() and not turno.frio(), "reabertura inicia aquecedor em estado desconhecido")
	e.progresso.minutos = 1440 + 9 * 60
	await t.rota.viajar(TurnoPolar.MINA)
	conferir(t.cena.is_empty() and t.fila.is_empty(), "reabertura não repete cenas da mina")
	conferir(turno.mina.temperatura == InteriorPolar.TEMPERATURA_INCERTA and not turno.mina.chaleira, "visual desconhecido na reabertura")
	conferir(t.faixa.text.contains(Roteiro.fala("mina.incerto.concluida")), "HUD indica leitura pendente com relatório salvo")
	t.interagir("Sol")
	conferir(e.fala_visivel() == Roteiro.fala("mina.sol.incerta_concluida"), "Sol reconhece relatório salvo sem presumir aquecedor")
	t.avancar(true)
	conferir(turno.fala_atual("mina.volta") == Roteiro.fala("mina.bruma.incerta_concluida"), "Bruma explica que processos não voltam sozinhos")
	e.abrir_terminal(Campanha.VIGIA, "pc-mina")
	var pc := e.terminal
	pc.missao_aberta.emit({"objetivos": ["shell", "vigia"], "dicas": ["a", "b", "c", "d"], "validavel": true})
	var leitura := {"missao": Campanha.VIGIA, "objetivos": [true, true], "completa": true, "sondas": {"aceso": false}}
	pc.validacao.emit(leitura)
	conferir(turno.frio() and t.fila.is_empty() and e.progresso.completa(Campanha.VIGIA), "leitura fria após reabertura não repete queda nem apaga conquista")
	e.sair_do_terminal()
	t.interagir("Sol")
	conferir(e.fala_visivel() == Roteiro.fala("mina.sol.reacender"), "Sol orienta religar o vigia após reabertura")
	t.avancar(true)
	leitura.sondas.aceso = true
	pc.validacao.emit(leitura)
	pc.validacao.emit(leitura)
	conferir(turno.quente() and t.fila.is_empty() and t.cena.is_empty(), "religar após reabertura aquece sem repetir cena")
	e.queue_free()
	await process_frame


func _exploracao_fisica(e: Estacao, t: Teatro) -> void:
	t.interagir("cofre-arquivo")
	conferir(t.cena == "estacao.cofre", "cofre do arquivo é interativo")
	t.avancar()
	conferir(Roteiro.diario(t.memoria, true).contains(Roteiro.fala("estacao.cofre.diario")), "nota do cofre entra no diário")
	t.interagir("entrada-atlas")
	conferir(t.atlas.ativa, "entrada física abre a Estação Linux")
	t.atlas.alternar()
	conferir(not t.atlas.ativa, "saída devolve a estação base")
	e.porta_aberta = false
	t.interagir("doca-sinais")
	conferir(e.fala_visivel() == Roteiro.fala("rota.doca_fechada"), "doca explica que o servidor ainda está trancado")
	e.fechar_fala()
	e.porta_aberta = true
	await t.interagir("doca-sinais")
	conferir(t.rota.local == 1 or t.rota.viajando, "doca aberta inicia a viagem à Rota dos Sinais")
	while t.rota.viajando:
		await process_frame
	if t.cena == "Clank":
		t.avancar(true)
	await t.rota.viajar(0)


func _ilhas(e: Estacao, t: Teatro) -> void:
	var posicao := e.jogador.position
	await t.rota.viajar()
	conferir(t.cena == "Clank" and t.rota.local == 1, "cena de desembarque")
	t.avancar()
	conferir(e.interagir() == "pc-norte", "PC do Norte acessível")
	t.mundo.brain.projetar(RotaSinais.MISSAO, {"objetivos": [true, false, false, false]})
	conferir(t.rota.monitores[1].nome.text.ends_with("24101"), "porta pronta sem recibo")
	var norte := e.terminal
	e.sair_do_terminal()
	await t.rota.viajar()
	conferir(e.interagir() == "pc-sul", "PC do Sul acessível")
	conferir(e.terminal != norte and e.terminal.missao == norte.missao, "dois terminais no mesmo laboratório")
	conferir(t.rota.monitores[2].nome.text.ends_with("!"), "Sul herda a leitura do Norte")
	t.mundo.brain.projetar(RotaSinais.MISSAO, {"objetivos": [true, true, true, true]})
	for pc in t.rota.monitores.values():
		conferir(pc.nome.text.ends_with("RX"), "recibo em ambas as ilhas")
	t.invalidar()
	conferir(t.rota.monitores[1].nome.text.ends_with("?"), "queda limpa a leitura")
	e.sair_do_terminal()
	await t.rota.viajar()
	conferir(e.jogador.position == posicao and t.rota.local == 0 and not t.rota.viajando, "volta à estação")


func _dica_compartilhada(e: Estacao, t: Teatro) -> void:
	e.sair_do_terminal()
	t.interagir("Kernel")
	t.escolher(1)
	var pagina := e.fala_visivel()
	var tecla := InputEventKey.new()
	tecla.pressed = true
	tecla.keycode = KEY_F1
	e._input(tecla)
	var estudo := e.brain.estudo(PrimeirosPassos.MISSAO)
	conferir(e._caixa.lendo_dica and estudo.dicas_lidas == 1 and e.fala_visivel().contains(estudo.dica), "Kernel oferece a pista do CRT")
	e.fechar_fala(true)
	conferir(e.fala_visivel() == pagina and t.escolha == 1, "fecha ajuda preservando a escolha")
	t.avancar(true)
	e.abrir_terminal(PrimeirosPassos.MISSAO)
	e.mostrar_dica()
	conferir(estudo.dicas_lidas == 2, "terminal continua a dica de Kernel")


func _oficina(t: Teatro, arquivo: String) -> void:
	t.interagir("Kernel")
	t.escolher(1)
	t.avancar()
	conferir(t.cena == "kernel.cha", "pausa para chá")
	t.avancar()
	t.avancar()
	t.interagir("Kernel")
	t.avancar()
	conferir(t.cena == "kernel.disco", "revisita ao arquivo")
	t.avancar()
	t.avancar()
	var estudo := ContextoPedagogico.new("first-boot")
	estudo.receber({"objetivos": ["a", "b", "c", "d", "e"]})
	estudo.observar_validacao({"objetivos": [true, true, true, true, false], "sondas": {"disquete": false}})
	t.mundo.objetivo._orientar(estudo, t.mundo.progresso, false)
	conferir(t.mundo.objetivo.atual.text.contains("CALL=LUME"), "rótulo em checkpoints antigos")
	var leitura := {"objetivos": [true, true, true, true, false], "sondas": {"turno": true}}
	t.mundo.brain.projetar("first-boot", leitura)
	t.mundo.brain.projetar("first-boot", leitura)
	conferir(t.fila.count("kernel.lume") == 1 and t.oficina.chamada, "um chamado por leitura")
	leitura.sondas.turno = false
	t.mundo.brain.projetar("first-boot", leitura)
	conferir(not t.oficina.chamada and t.fila.is_empty(), "sonda muda sem trocar objetivos")
	leitura.sondas.turno = true
	t.mundo.brain.projetar("first-boot", leitura)
	t._proxima()
	conferir(t.cena == "kernel.lume", "revela o indicativo")
	t.avancar()
	t.avancar()
	t.invalidar()
	conferir(eventos.count(&"HistoricalArtifactDiscovered") == 1, "disquete único")
	var memoria := Progresso.carregar(arquivo).historia
	conferir(not t.oficina.chamada and memoria.has("kernel.cha"), "visita sobrevive à queda")
	conferir(Roteiro.encontro("Kernel", memoria) == "kernel.amigo", "inversão de papéis")


func _escuta(t: Teatro, idioma: String) -> void:
	var radio := t.mundo._radio.observador.equipamento
	conferir(Roteiro.diario(t.memoria, true).contains(Roteiro.fala("escuta.convite")), "convite ao turno")
	radio.observar(false, false)
	radio.observar(true, true)
	conferir(Roteiro.encontro("Kernel", t.memoria) != "escuta", "memória não basta para abrir o turno")
	conferir(radio.estado == EstadoEquipamento.Estado.EM_RECUPERACAO, "uma leitura ainda não basta")
	t.interagir("Kernel")
	conferir(t.cena != "escuta", "ignora portadora provisória")
	t.avancar(true)
	radio.observar(true, true)
	t._proxima()
	if t.cena == "retorno":
		t.avancar()
	t.interagir("Kernel")
	conferir(t.cena == "escuta" and t.mundo.fala_visivel().contains("LUME"), "registro muda a escuta")
	t.avancar(true)
	conferir(not t.memoria.has("escuta"), "cancelar preserva o turno")
	t.interagir("Kernel")
	t.avancar()
	if idioma == "en":
		t.escolher(1)
	var parceiro := "Iris" if idioma == "en" else "Kernel"
	t.avancar()
	conferir(t.cena == "escuta." + parceiro, "companhia do plantão")
	t.avancar(true)
	radio.definir(EstadoEquipamento.Estado.DESCONHECIDO)
	var salva := Progresso.carregar(t.mundo.arquivo_progresso).historia
	conferir(Roteiro.encontro("Kernel", salva) == "escuta." + parceiro, "retoma resposta sem votar de novo")
	t.interagir("Kernel")
	t.avancar()
	conferir(Roteiro.diario(t.memoria, true).contains(Roteiro.fala("escuta.diario") % parceiro), "diário guarda turno")
	conferir(Roteiro.encontro("Kernel", t.memoria, true) != "escuta", "turno único")
	conferir(Roteiro.encontro("Kernel", {"queda": "Iris"}, true) == "escuta", "recuperação sem prólogo")


func _credencial(e: Estacao, t: Teatro) -> void:
	var id := Campanha.IDENTIDADE
	conferir(e.fala_do_npc().contains(Roteiro.fala("credencial.sem-leitura")), "técnico explica o cadastro antes da leitura")
	var terminal := e.terminal
	terminal.missao_aberta.emit({"objetivos": ["a", "b", "c"], "validavel": true})
	var leitura := {"missao": id, "objetivos": [false, false, false], "completa": false,
		"sondas": {"resposta-presente": false, "identidade-presente": true}}
	terminal.validacao.emit(leitura)
	conferir(e.objetivo.atual.text.contains("resposta.txt") and t.faixa.text.contains("0/3"), "arquivo ausente e cadastro vazio")
	leitura.sondas["resposta-presente"] = true
	terminal.validacao.emit(leitura)
	conferir(e.objetivo.atual.text.contains("cat ~/resposta.txt"), "arquivo presente com resposta rejeitada")
	leitura.objetivos[0] = true
	terminal.validacao.emit(leitura)
	conferir(t.faixa.text.contains("1/3") and t.cena.is_empty(), "correção sem tomar o foco")
	conferir(e.fala_do_npc().contains(Roteiro.fala("credencial.codigo-ok")), "técnico reconhece correção")
	leitura.observados = [false, true, true]
	terminal.validacao.emit(leitura)
	conferir(t.faixa.text.contains(Roteiro.fala("credencial.incerta")), "leitura parcial não confirma cadastro")
	t.encerrar(terminal)
	conferir(t.credencial(id) == Roteiro.fala("credencial.sem-leitura") and not e.progresso.completa(id), "fim da sessão limpa a leitura")


func _indice(e: Estacao, t: Teatro) -> void:
	var id := Campanha.MANUAL
	var leitura := {"objetivos": [true, false, false]}
	t.mundo.brain.projetar(id, leitura)
	conferir(not t.indice_mira.visible, "código sozinho não confirma o índice")
	leitura.objetivos[2] = true
	t.mundo.brain.projetar(id, leitura)
	conferir(t.indice_mira.visible and t.cena.is_empty(), "ficha no mapa sem interromper o jogador")
	t.interagir("Mira")
	conferir(e.fala_visivel() == Roteiro.fala("indice.mira"), "Mira reage ao índice confirmado")
	t.avancar(true)
	leitura.observados = [true, true, false]
	t.mundo.brain.projetar(id, leitura)
	conferir(not t.indice_mira.visible, "leitura inconclusiva recolhe ficha provisória")
	leitura.erase("observados")
	t.mundo.brain.projetar(id, leitura)
	conferir(t.indice_mira.visible, "readquirir leitura devolve ficha")
	t.invalidar(id)
	conferir(not t.indice_mira.visible, "desconexão limpa a ficha provisória")
