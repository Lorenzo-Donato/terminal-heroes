extends SceneTree
## Percorre a planta pelas mesmas indicações que o jogador recebe no HUD.
const PASSOS := {"←": Vector2i.LEFT, "→": Vector2i.RIGHT, "↑": Vector2i.UP, "↓": Vector2i.DOWN}
var falhas := 0


func _initialize() -> void:
	_executar.call_deferred()


func conferir(ok: bool, descricao: String) -> void:
	if not ok:
		falhas += 1
		printerr("FALHOU: ", descricao)


func _tecla(e: Estacao, codigo: Key) -> void:
	var evento := InputEventKey.new()
	evento.keycode = codigo
	evento.physical_keycode = codigo
	evento.pressed = true
	e._input(evento)


func _executar() -> void:
	Configuracoes.sons_ativos = false
	for idioma in ["pt", "en"]:
		Configuracoes.idioma_ativo = idioma
		await _visitar()
	await create_timer(0.4).timeout
	print("Estação Linux: %d falhas" % falhas)
	quit(int(falhas > 0))


func _visitar() -> void:
	var e := Estacao.new()
	e.arquivo_progresso = "user://atlas-%d.json" % OS.get_process_id()
	e.conectar_terminal = false
	root.add_child(e)
	e.teatro = Teatro.new()
	e.teatro.instalar(e)
	await process_frame
	var anterior := e.jogador.position
	var a := e.teatro.atlas
	_tecla(e, KEY_L)
	conferir(a.ativa and e.fala_visivel().contains("cd .."), "primeira explicação")
	e.fechar_fala()
	_conferir_mapa(a)
	_tecla(e, KEY_E)
	conferir(a.etapa == 0 and e.fala_visivel().contains("pwd"), "investigar sem acertar")
	e.fechar_fala()
	_seguir(e, a)
	_experimentos(e, a)
	_terminal(e, a)
	_tecla(e, KEY_L)
	conferir(not a.ativa and e.jogador.position == anterior and e.teatro.camera.limit_left == 0, "volta ao ponto de saída")
	_tecla(e, KEY_L)
	conferir(a.ativa and e.jogador.controlado and not e._caixa.visible, "revisita sem repetir tutorial")
	_tecla(e, KEY_L)
	var caminho := ProjectSettings.globalize_path(e.arquivo_progresso)
	e.queue_free()
	await process_frame
	if FileAccess.file_exists(caminho):
		DirAccess.remove_absolute(caminho)


func _conferir_mapa(a: EstacaoLinux) -> void:
	var mapa := a.mapa
	var livres := mapa.alcancaveis(mapa.inicio)
	conferir(mapa.salas.size() == 22, "raiz, dezoito pastas e três subpastas")
	for sala in mapa.salas:
		conferir(livres.has(sala.rect.get_center()) == (sala.nome != "/root"), "acesso " + sala.nome)
		conferir(not CatalogoIdiomas.texto(Configuracoes.idioma_ativo, "teatro", "atlas." + sala.nome, "").is_empty(), "texto " + sala.nome)
		if sala.nome == "/":
			continue
		var delta := Vector2i.DOWN if sala.porta.y < 16 else Vector2i.UP
		var pai := PlantaLinux.pasta(mapa, sala.porta + delta)
		conferir(pai == PlantaLinux.pai(sala.nome), "pai de " + sala.nome)
	conferir(PlantaLinux.pai("/") == "/", "raiz é seu próprio pai")


func _seguir(e: Estacao, a: EstacaoLinux) -> void:
	var ponto := a.mapa.inicio
	for i in a.ROTEIRO.size():
		var alvo: String = a.ROTEIRO[i]
		for passo in 100:
			if a._destino() == alvo:
				break
			var seta := PlantaLinux.direcao(a.mapa, ponto, alvo)
			ponto += PASSOS[seta]
			if not a.mapa.andavel(ponto):
				conferir(false, "obstáculo antes de %s em %s" % [alvo, ponto])
				return
			e.jogador.position = a.BASE + GerenciadorTiles.centro(ponto)
			a._atualizar()
		conferir(a._hud.text.contains("[ E ]"), "interação no destino " + alvo)
		_tecla(e, KEY_E)
		conferir(a.etapa == i + 1 and not e.fala_visivel().is_empty(), "charada " + alvo)
		e.fechar_fala()


func _experimentos(e: Estacao, a: EstacaoLinux) -> void:
	for nome in ["/tmp", "/dev", "/tmp", "/var/log"]:
		e.jogador.position = a.BASE + GerenciadorTiles.centro(a.mapa.sala(nome).rect.get_center())
		_tecla(e, KEY_E)
		if nome == "/dev":
			conferir(e.fala_visivel().contains(a._texto("descarte")), "descarta a cópia")
		if nome == "/var/log":
			conferir(e.fala_visivel().contains("/dev → /tmp"), "registra últimas passagens")
		e.fechar_fala()
	conferir(a._rascunho, "original preservado")
	_tecla(e, KEY_L)
	conferir(not a._rascunho and a._passagens == 0, "limpa temporários e contador")
	_tecla(e, KEY_L)


func _terminal(e: Estacao, a: EstacaoLinux) -> void:
	_tecla(e, KEY_T)
	conferir(e.roteador.no_terminal() and e.terminal.identidade == "pc-atlas", "terminal exclusivo")
	conferir(e.objetivo.intro.text.contains("/var/log"), "contexto da sala no terminal")
	conferir(not a._hud.visible and not e.teatro.faixa.visible, "HUD não invade o shell")
	var l := InputEventKey.new()
	l.keycode = KEY_L
	l.pressed = true
	conferir(not e.teatro.tratar(l), "letra l passa para o shell")
	e.terminal.missao_aberta.emit({"objetivos": ["a","b","c","d"], "validavel": true})
	var v := {"missao": Campanha.LINUX, "objetivos": [true,true,true,true], "completa": true}
	e.terminal.validacao.emit(v)
	conferir(e.progresso.completa(Campanha.LINUX) and Campanha.concluidas(e.progresso) == 0, "visita opcional")
	conferir(a.placas["/"].text.contains("✓"), "placa acesa")
	v.objetivos[1] = false
	v.completa = false
	e.terminal.validacao.emit(v)
	conferir(a.placas["/"].text.contains("○") and e.progresso.completa(Campanha.LINUX), "erro preserva conquista")
	e.teatro.invalidar()
	conferir(a.placas["/"].text.contains("?"), "perda de leitura")
	e.sair_do_terminal()
	conferir(not e.objetivo.visible and a._hud.visible and not e.teatro.faixa.visible, "retorno ao passeio")
