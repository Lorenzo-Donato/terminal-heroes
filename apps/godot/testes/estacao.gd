extends SceneTree
## Testes da estação gerada (M3) com física de verdade: andar, colidir com parede, água e
## objetos, câmera e interações. As posições saem do próprio mapa, então valem para qualquer
## semente.
## godot --headless --path apps/godot --script res://testes/estacao.gd

const PECA := GerenciadorTiles.PECA

var _falhas := 0
var _estacao: Estacao
var _etapa := 0
var _quadros := 0
var _inicio := Vector2.ZERO
var _alvo := Vector2i.ZERO
var _passo := Vector2i.ZERO


const PROGRESSO := "user://teste-estacao-progresso.json"
const CONFIGURACOES := "user://teste-estacao-configuracoes.cfg"


func _initialize() -> void:
	root.set_deferred("size", Vector2i(Estacao.TELA))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESSO))
	_estacao = load("res://cenas/estacao.tscn").instantiate()
	_estacao.arquivo_progresso = PROGRESSO
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIGURACOES))
	_estacao.arquivo_configuracoes = CONFIGURACOES
	_estacao.conectar_terminal = false
	_estacao.teclado_move_jogador = false
	root.add_child(_estacao)


func conferir(certo: bool, mensagem: String) -> void:
	if not certo:
		_falhas += 1
		printerr("FALHOU: ", mensagem)


## Uma etapa por vez, cada uma com alguns quadros de física.
func _physics_process(_delta: float) -> bool:
	_quadros += 1
	var etapa := _etapa
	call("_etapa_%d" % _etapa, _estacao.jogador, _estacao.mapa)
	if _etapa == -1:
		return true
	if _quadros > 600:
		conferir(false, "etapa %d não terminou" % etapa)
		quit(1)
		return true
	return false


func _etapa_0(j: Pinguim, mapa: Mapa) -> void:
	conferir(j.sprite.animation == "parado_norte", "jogador começa parado, olhando a porta")
	conferir(_estacao.interativo_perto().is_empty(), "nada perto no começo")
	conferir(_estacao.terreno.get_used_cells().size() == mapa.largura * mapa.altura, "terreno cobre o mapa")
	conferir(not j.controlado, "o teste escreve em entrada no lugar do teclado")
	_inicio = j.position
	j.entrada = Vector2(1, 1).normalized()
	_proxima()


func _etapa_1(j: Pinguim, mapa: Mapa) -> void:
	if _quadros == 30:
		var andado := j.position - _inicio
		conferir(absf(andado.x - andado.y) < 0.5 and andado.x > 20, "anda na diagonal: %s" % andado)
		conferir(j.sprite.animation == "andar_sudeste", "anima andando para sudeste")
		var esperado := j.velocidade * 30.0 / Engine.physics_ticks_per_second
		conferir(absf(andado.length() - esperado) < 1.0, "diagonal na mesma velocidade (%.1f de %.1f)" % [andado.length(), esperado])
		# Embaixo de uma parede livre da sala de entrada, andando para cima.
		var r: Rect2i = mapa.sala("entrada")["rect"]
		_alvo = Vector2i(-1, -1)
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, r.position.y + 2)
			if mapa.objeto_em(Vector2i(x, r.position.y)).is_empty() and mapa.andavel(c) and c != mapa.npc:
				_alvo = c
				break
		conferir(_alvo.x >= 0, "achou uma parede livre")
		_ir(_alvo, Vector2.UP)
		_proxima()


func _etapa_2(j: Pinguim, mapa: Mapa) -> void:
	if _quadros == 120:
		var topo := float(_alvo.y - 2) * PECA # a borda de baixo da parede
		conferir(j.position.y > topo - 4 and j.position.y < topo + 12, "parede segura o jogador (y = %.1f, parede em %.0f)" % [j.position.y, topo])
		conferir(j.sprite.animation == "andar_norte", "anima andando para o norte")
		# Na beira do mar, andando para a água.
		var beira := _beira_do_mar()
		conferir(beira[0].x >= 0, "achou a beira do mar")
		_alvo = beira[0]
		_passo = beira[1]
		_ir(_alvo, Vector2(_passo))
		_proxima()


func _etapa_3(j: Pinguim, mapa: Mapa) -> void:
	if _quadros == 120:
		var celula := _estacao.celula_de(j.position)
		conferir(not mapa.e_alto(celula), "a água segura o jogador (parou em %s, beira %s)" % [celula, _alvo])
		conferir(j.position.distance_to(Estacao.centro(_alvo)) > 4, "andou até a água")
		var crt: Vector2i = mapa.objetos_da("crt")[0]["celula"]
		_alvo = crt
		_ir(crt + Vector2i(0, 2), Vector2.UP)
		_proxima()


func _etapa_4(j: Pinguim, mapa: Mapa) -> void:
	if _quadros == 120:
		var base := Estacao.centro(_alvo).y + PECA / 2.0
		conferir(j.position.y > base and j.position.y < base + 24, "o CRT colide (y = %.1f, base em %.0f)" % [j.position.y, base])
		conferir(_estacao.interativo_perto().get("nome") == "crt", "CRT ao alcance")
		j.entrada = Vector2.ZERO
		j.position = _estacao.npc.position + Vector2(24, 8)
		_proxima()


func _etapa_5(j: Pinguim, mapa: Mapa) -> void:
	if _quadros == 2:
		conferir(j.sprite.animation.begins_with("parado_"), "parado sem entrada")
		conferir(_estacao.interagir() == "npc", "conversa com o NPC")
		conferir(_estacao.fala_visivel().contains("CRT"), "NPC fala do terminal")
		conferir(_estacao.npc.direcao == Pinguins.direcao_de(Vector2(24, 8)), "NPC vira para o jogador")
		conferir(_estacao.interagir() == "" and _estacao.fala_visivel() == "", "interagir de novo fecha a fala")
		var servidor := mapa.sala("servidor")
		_alvo = servidor["porta"]
		_passo = _lado_de_fora(_alvo, servidor["rect"])
		j.position = Estacao.centro(_alvo + _passo)
		j.entrada = -Vector2(_passo)
		_proxima()


func _etapa_6(j: Pinguim, mapa: Mapa) -> void:
	if _quadros == 60:
		conferir(_estacao.celula_de(j.position) == _alvo + _passo, "o portão trancado segura o jogador")
		j.entrada = Vector2.ZERO
		conferir(_estacao.interagir() == "porta", "porta ao alcance")
		conferir(_estacao.fala_visivel().contains("permissão"), "porta trancada fala de permissão")
		_estacao.interagir()
		var painel: Vector2i = mapa.objetos_da("painel")[0]["celula"]
		j.position = Estacao.centro(painel + _passo)
		_proxima()


func _etapa_7(j: Pinguim, mapa: Mapa) -> void:
	if _quadros == 2:
		conferir(_estacao.interagir() == "painel", "painel ao alcance")
		conferir(_estacao.fala_visivel().contains("ACESSO NEGADO"), "painel nega o acesso")
		j.position = Estacao.centro(mapa.inicio)
		_proxima()


func _etapa_8(j: Pinguim, mapa: Mapa) -> void:
	if _quadros == 30:
		conferir(_estacao.fala_visivel().contains("ACESSO NEGADO"), "a fala permanece aberta durante a leitura")
		_apertar(KEY_ESCAPE)
		conferir(_estacao.roteador.atual == RoteadorEntrada.Contexto.EXPLORACAO, "fala fechada volta à exploração")
		var camera: Camera2D = j.get_node("Camera")
		conferir(camera.is_current() and camera.limit_right == mapa.largura * PECA and camera.limit_bottom == mapa.altura * PECA,
			"câmera segue o jogador, presa ao mapa")
		var crt: Vector2i = mapa.objetos_da("crt")[0]["celula"]
		j.position = Estacao.centro(crt + Vector2i.DOWN)
		_proxima()


## M4: o CRT abre o terminal por cima da estação, sem trocar de cena.
func _etapa_9(j: Pinguim, _mapa: Mapa) -> void:
	if _quadros == 5:
		_conferir_dica_longa_e_pausar()
		return
	if _quadros != 2:
		return
	var r := _estacao.roteador
	conferir(_estacao.interagir() == "crt", "CRT ao alcance")
	conferir(r.atual == RoteadorEntrada.Contexto.TERMINAL_ACOPLADO, "CRT abre o terminal acoplado")
	conferir(_estacao.is_inside_tree() and root.get_child_count() == 1, "sem troca de cena")
	var t := _estacao.terminal
	conferir(t != null and t.visible and t.missao == "who-am-i", "o CRT abre a primeira missão da campanha")
	var tela: Vector2 = _estacao.tela()
	conferir(t.get_global_rect().position.y > tela.y * 0.3 and t.get_global_rect().end.y <= tela.y, "acoplado na parte de baixo: %s em %s" % [t.get_global_rect(), tela])
	conferir((j.get_node("Camera") as Camera2D).offset.y > 50, "acoplado, a câmera desce para o pinguim aparecer em cima")
	conferir(not j.controlado and r.acao(_tecla(KEY_E)) == "" and r.acao(_tecla(KEY_ESCAPE)) == "",
		"no terminal, E e Esc vão para o shell")
	_apertar(KEY_F11)
	conferir(r.atual == RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA, "F11 vai para tela cheia")
	conferir(t.get_global_rect().position.y == MosaicoTerminal.MARGEM and t.size.y > 300 and _objetivo_livre_do_terminal(),
		"tela cheia ocupa a altura da tela com o painel na coluna reservada")
	_apertar(KEY_F11)
	conferir(r.atual == RoteadorEntrada.Contexto.TERMINAL_ACOPLADO, "F11 volta para acoplado")
	_apertar(KEY_F10)
	conferir(r.atual == RoteadorEntrada.Contexto.EXPLORACAO and not t.visible, "F10 volta à estação e esconde o terminal")
	conferir((j.get_node("Camera") as Camera2D).offset == Vector2.ZERO, "câmera volta ao centro")
	conferir(_estacao.terminal == t, "a sessão continua (o mesmo terminal)")
	_estacao.interagir()
	conferir(_estacao.terminal == t and t.visible, "reabrir mostra a mesma sessão")
	_apertar(KEY_F12)
	conferir(r.atual == RoteadorEntrada.Contexto.PAUSA and paused and not t.is_visible_in_tree(), "F12 mostra só a pausa")
	_apertar(KEY_ESCAPE)
	conferir(r.atual == RoteadorEntrada.Contexto.TERMINAL_ACOPLADO and not paused, "Esc tira da pausa de volta ao terminal")
	t.missao_aberta.emit({"titulo": "Primeiro contato", "objetivos": ["whoami", "ls"]})
	conferir(_estacao.objetivo.visible, "painel de objetivo aparece com o contexto do labd")
	conferir(_objetivo_livre_do_terminal(), "acoplado, o painel de objetivo fica ao lado do terminal, sem cobrir o texto")
	_apertar(KEY_F11)
	conferir(_estacao.objetivo.visible and _objetivo_livre_do_terminal(), "em tela cheia também, numa coluna à direita")
	_apertar(KEY_F11)
	var largura_com_painel := t.size.x
	t.pediu_purista.emit()
	conferir(TerminalVivo.purista and not _estacao.objetivo.visible and t.size.x > largura_com_painel,
		"modo purista: o terminal fica com a largura toda, sem painel")
	conferir(Configuracoes.carregar(CONFIGURACOES).purista, "o modo purista fica salvo")
	conferir(r.atual == RoteadorEntrada.Contexto.TERMINAL_ACOPLADO and t.visible, "o modo purista não tira do terminal")
	t.fonte_mudou.emit(16)
	conferir(Configuracoes.carregar(CONFIGURACOES).tamanho_fonte == 16, "a letra mudada pelo teclado fica salva")
	t.pediu_purista.emit()
	conferir(not TerminalVivo.purista and _estacao.objetivo.visible and _objetivo_livre_do_terminal(),
		"de volta, o painel volta à coluna dele")
	_conferir_dicas(t)
	var objetivo_longo := "Examine a configuração do rádio e compare com o registro de erros da estação"
	var dica_longa := "Confira a antena, conte os erros e corrija a frequência no arquivo de configuração. ".repeat(4)
	t.missao_aberta.emit({
		"titulo": "The Silent Radio",
		"objetivos": [objetivo_longo, objetivo_longo, objetivo_longo, objetivo_longo],
		"dicas": [dica_longa],
	})
	_apertar(KEY_F1)


func _conferir_dica_longa_e_pausar() -> void:
	var painel := _estacao.objetivo
	conferir(painel.dica.is_visible_in_tree() and painel.dica.max_lines_visible == -1 and
			painel.leitura.get_global_rect().end.y <= _estacao.tela().y,
		"a dica longa cabe na leitura (leitura %s, painel %s, mínimos %s/%s em %s)" % [
			painel.leitura.get_global_rect(), painel.get_global_rect(), painel.leitura.get_combined_minimum_size(),
			painel.get_combined_minimum_size(), _estacao.tela()])
	conferir(_objetivo_livre_do_terminal(), "a dica longa continua na coluna reservada")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIGURACOES))
	_estacao.terminal.sessao_encerrada.emit(0)
	var r := _estacao.roteador
	conferir(r.atual == RoteadorEntrada.Contexto.EXPLORACAO and _estacao.terminal == null, "exit fecha o terminal")
	conferir(_estacao.objetivo.visible, "o objetivo continua na exploração")
	_apertar(KEY_ESCAPE)
	conferir(r.atual == RoteadorEntrada.Contexto.PAUSA and paused, "Esc pausa na exploração")
	_proxima()


func _conferir_dicas(t: TerminalVivo) -> void:
	t.missao_aberta.emit({"titulo": "Primeiro contato", "objetivos": ["whoami"], "dicas": ["um", "dois", "três", "quatro"]})
	_conferir_dica("acoplado", "Dica 1 de 4: um")
	_apertar(KEY_F11)
	_conferir_dica("tela cheia", "Dica 2 de 4: dois")
	t.pediu_purista.emit()
	conferir(not _estacao.objetivo.is_visible_in_tree(), "modo purista começa sem painel")
	var largura_purista := t.size.x
	_conferir_dica("tela cheia purista", "Dica 3 de 4: três")
	conferir(t.size.x < largura_purista and _objetivo_livre_do_terminal(), "F1 no purista reserva uma área para a dica")
	_estacao._tempo_dica.start(0.05)
	_apertar(KEY_F11)
	_conferir_dica("acoplado purista", "Dica 4 de 4: quatro")
	conferir(_objetivo_livre_do_terminal(), "a dica não sobrepõe o terminal acoplado")
	conferir(_estacao._tempo_dica.time_left > 1.0, "cada F1 renova o tempo da dica no modo purista")
	t.pediu_purista.emit()


func _objetivo_livre_do_terminal() -> bool:
	var terminal := _estacao.terminal
	var objetivo := _estacao.objetivo
	if terminal == null or not terminal.is_visible_in_tree() or not objetivo.visible:
		return true
	return not terminal.get_global_rect().intersects(objetivo.get_global_rect())


func _conferir_dica(modo: String, texto: String) -> void:
	_apertar(KEY_F1)
	conferir(_estacao.objetivo.dica.is_visible_in_tree() and _estacao.objetivo.dica.text == texto,
		"F1 exibe a próxima dica no terminal %s" % modo)
	var camada_painel := _estacao.objetivo.get_parent() as CanvasLayer
	conferir(camada_painel.layer > _estacao._camada_terminal.layer,
		"F1: o painel de dicas é desenhado acima do terminal %s" % modo)


func _etapa_10(j: Pinguim, _mapa: Mapa) -> void:
	if _quadros == 5:
		conferir(_estacao.roteador.atual == RoteadorEntrada.Contexto.PAUSA, "a pausa segura")
		var parado := j.position
		j.entrada = Vector2.RIGHT
		_inicio = parado
	elif _quadros == 20:
		conferir(j.position == _inicio, "na pausa o pinguim não anda")
		_apertar(KEY_ESCAPE)
		conferir(_estacao.roteador.atual == RoteadorEntrada.Contexto.EXPLORACAO and not paused, "Esc retoma")
	elif _quadros == 40:
		conferir(j.position.x > _inicio.x, "depois da pausa anda de novo")
		j.entrada = Vector2.ZERO
		_proxima()


## Campanha e M5: o labd confere os objetivos; cada missão concluída fica salva e o CRT passa à
## próxima; a última (Permission Gate) abre o portão e deixa a luz verde.
func _etapa_11(j: Pinguim, mapa: Mapa) -> void:
	var servidor: Dictionary = mapa.sala("servidor")
	var porta: Vector2i = servidor["porta"]
	var fora := _lado_de_fora(porta, servidor["rect"])
	if _quadros == 2:
		_conferir_first_boot()
		conferir(_estacao.missao_atual() == "who-am-i" and Campanha.concluidas(_estacao.progresso) == 0, "a campanha começa do início")
		_estacao.abrir_terminal(_estacao.missao_atual())
		var t := _estacao.terminal
		t.missao_aberta.emit({"titulo": "Who Am I?", "objetivos": ["a", "b"], "validavel": true, "dicas": ["olhe", "faça"]})
		_apertar(KEY_F10)
		j.position = Estacao.centro(mapa.npc + Vector2i.DOWN)
	elif _quadros == 4:
		_estacao.interagir()
		conferir(_estacao.fala_visivel() == "Dica 1 de 2: olhe", "o pinguim da estação dá a primeira dica")
		_estacao.fechar_fala()
		_estacao.interagir()
		conferir(_estacao.fala_visivel() == "Dica 2 de 2: faça", "e depois a próxima")
		_estacao.fechar_fala()
		_estacao.abrir_terminal(_estacao.missao_atual())
		_apertar(KEY_F1)
		conferir(_estacao.objetivo.dica.visible and _estacao.objetivo.dica.text == "Dica 1 de 2: olhe",
			"F1 mostra a dica no painel de objetivos, na mesma lista do pinguim (depois da última, recomeça)")
		var t := _estacao.terminal
		_conferir_validacoes_invalidas(t)
		t.validacao.emit({"missao": t.missao, "objetivos": [false, false], "completa": false})
		conferir(not _estacao._comemorar.ocupado(), "a primeira conferência não avisa nada")
		t.validacao.emit({"missao": t.missao, "objetivos": [true, false], "completa": false})
		conferir(_estacao.objetivo.lista.text.count("✓") == 1, "o painel marca os objetivos cumpridos")
		conferir(_estacao._comemorar.visible and _estacao._comemorar.text.begins_with("✓ a\n") and _estacao.objetivo.atual.text.begins_with("1/2 · Agora: b\n") and
			_estacao.objetivo.atual.text.contains("whoami"),
			"cumprir um objetivo explica o aprendizado e indica o próximo sem sair da bancada")
		_conferir_observacao_inconclusiva(t)
		_conferir_checkpoint_falho(t)
		t.validacao.emit({"missao": t.missao, "objetivos": [true, true], "completa": true})
		conferir(_estacao.progresso.completa("who-am-i") and _estacao.missao_atual() == "forgotten-manual", "concluída, o CRT passa à próxima")
		conferir(_estacao._comemorar.text.contains("Missão concluída"), "a conclusão aparece antes dos avisos de passos na fila")
		_estacao._comemorar.limpar()
		t.validacao.emit({"missao": t.missao, "objetivos": [true, true], "completa": true})
		conferir(not _estacao._comemorar.ocupado(), "a mesma conclusão não toca outra comemoração")
		conferir(not _estacao.porta_aberta and not _portao(porta).aberto, "a porta só abre na última missão")
		_conferir_continuidade()
		for missao in ["forgotten-manual", "home-for-everything", "before-the-storm", "silent-radio", Campanha.PORTA]:
			_estacao.abrir_terminal(_estacao.missao_atual())
			conferir(_estacao.terminal.missao == missao, "o CRT abre %s" % missao)
			_conferir_validacao_missao(missao, j)
			if missao == "before-the-storm":
				conferir(_estacao.clima.atual == Clima.TEMPESTADE, "Before the Storm concluída: a nevasca começa")
				conferir(_estacao.fala_do_npc().contains("rádio caiu"), "e o pinguim da estação comenta na próxima conversa")
			elif missao == "silent-radio":
				conferir(_estacao.clima.atual == Clima.LIMPO, "The Silent Radio concluída: a tempestade passa")
		_apertar(KEY_F10)
		conferir(_estacao._radio.consultar().contains("sem sinal"), "seguir a campanha conserva a leitura do rádio")
		conferir(_estacao.porta_aberta and _portao(porta).aberto, "Permission Gate concluída: o portão abre")
		conferir(_painel().luz.color == Objeto.LUZ_LIBERADO, "a luz do painel fica verde")
		conferir(Campanha.concluidas(Progresso.carregar(PROGRESSO)) == Campanha.MISSOES.size(), "o progresso de todas as missões fica salvo")
	elif _quadros == 6:
		_ir(porta + fora * 2, Vector2(-fora))
	elif _quadros == 70:
		var dentro := _estacao.celula_de(j.position)
		conferir(servidor["rect"].has_point(dentro), "com o portão aberto dá para entrar no servidor (%s)" % dentro)
		j.entrada = Vector2.ZERO
		j.position = Estacao.centro(mapa.npc + Vector2i.DOWN)
	elif _quadros == 72:
		_estacao.interagir()
		conferir(_estacao.fala_visivel().contains("terminou tudo"), "com tudo concluído, o pinguim da estação comemora")
		_estacao.fechar_fala()
		_estacao.reiniciar_missao()
		conferir(not _estacao.porta_aberta and not _portao(porta).aberto, "reiniciar a Permission Gate fecha o portão")
		conferir(_painel().luz.color == Objeto.LUZ_TRANCADO, "e a luz volta ao vermelho")
		var salvo := Progresso.carregar(PROGRESSO)
		conferir(not salvo.completa(Campanha.PORTA) and salvo.completa("who-am-i"), "e só ela volta ao início no progresso")
		conferir(_estacao.missao_atual() == Campanha.PORTA, "o CRT volta a abrir a Permission Gate")
		_proxima()


func _etapa_12(j: Pinguim, mapa: Mapa) -> void:
	var aurora := _estacao._aurora_brain
	if _quadros == 1:
		conferir(_estacao.aurora.personagem == "peng-003", "Aurora usa o atlas peng-003")
		j.position = Estacao.centro(mapa.inicio)
		aurora.iniciar(mapa)
	if _quadros == 200:
		var frente := aurora._bancada + Vector2i.DOWN
		var colisao := _estacao.aurora.get_last_slide_collision()
		conferir(mapa.andavel(frente) and _estacao.aurora.position == Estacao.centro(frente),
			"Aurora termina em frente ao PC (%s, destino %s, estado %s, rota %s, colisão %s)" % [
				_estacao.aurora.position, Estacao.centro(frente), aurora.estado, aurora._trajeto,
				colisao.get_collider() if colisao != null else "nenhuma"])
		conferir(aurora.pinguim.direcao == Pinguins.direcao_de(Vector2.UP) and aurora.pinguim.entrada == Vector2.ZERO,
			"Aurora para voltada para o monitor")
		print("estacao: ", "todas as verificações passaram" if _falhas == 0 else "%d falha(s)" % _falhas)
		quit(0 if _falhas == 0 else 1)
		_etapa = -1


func _conferir_validacao_missao(missao: String, j: Pinguim) -> void:
	match missao:
		ObservadorRadio.MISSAO:
			_conferir_radio(j)
		DiagnosticoTempestade.MISSAO:
			_conferir_diagnostico_tempestade(_estacao.terminal)
		_:
			_estacao.terminal.missao_aberta.emit({"objetivos": ["Objetivo de teste"]})
			_estacao.terminal.validacao.emit({"missao": missao, "objetivos": [true], "completa": true})


func _conferir_diagnostico_tempestade(t: TerminalVivo) -> void:
	t.missao_aberta.emit({"objetivos": ["Mapas", "Diário", "Caminho", "Originais"], "validavel": true})
	var validacao := {"missao": t.missao, "objetivos": [true, true, false, false], "completa": false,
		"observados": [true, true, true, true],
		"sondas": {"caminho-na-copia": true, "original-ilha": false}}
	t.validacao.emit(validacao)
	conferir(_estacao.objetivo.atual.text.begins_with("2/4") and _estacao.objetivo.lista.text.count("✓") == 2,
		"Before the Storm preserva os dois backups aprovados")
	conferir(_estacao.objetivo.atual.text.contains("caminho do backup") and not _estacao.objetivo.lista.text.contains("caminho do backup") and _estacao.objetivo.lista.text.contains("cópia validada"),
		"cada objetivo pendente mostra sua causa e a ação de recuperação")
	validacao["objetivos"] = [true, true, true, true]
	validacao["checkpoint_pendente"] = true
	t.validacao.emit(validacao)
	conferir(not _estacao.objetivo.lista.text.contains("↳") and _estacao.objetivo.atual.text.begins_with("4/4"),
		"corrigir o caminho e restaurar os arquivos remove os diagnósticos na mesma bancada")
	conferir(not _estacao.progresso.completa(t.missao), "o feedback não antecipa a conquista")
	validacao.erase("checkpoint_pendente")
	validacao["completa"] = true
	t.validacao.emit(validacao)


func _conferir_first_boot() -> void:
	_estacao.abrir_terminal("who-am-i")
	_apertar(KEY_F11)
	var anterior := _estacao.terminal
	anterior._abrindo = true
	_apertar(KEY_B, true)
	conferir(_estacao.terminal == anterior and _estacao._bancada.troca_pendente == PrimeirosPassos.MISSAO,
		"a troca espera a abertura do PTY anterior antes de usar o mesmo CRT")
	anterior._abrindo = false
	_estacao._resolver_troca(_estacao._bancada)
	var t := _estacao.terminal
	conferir(t.missao == PrimeirosPassos.MISSAO and _estacao.missao_atual() == t.missao,
		"Ctrl+Shift+B começa o prólogo opcional, inclusive a partir de um save antigo")
	conferir(_estacao.roteador.atual == RoteadorEntrada.Contexto.TERMINAL_TELA_CHEIA, "a troca mantém a tela cheia")
	_apertar(KEY_N, true)
	conferir(_estacao.terminal.missao == "who-am-i" and not Progresso.carregar(PROGRESSO).tutorial_ativo,
		"pular salva a escolha e abre Who Am I? sem exigir etapas")
	_apertar(KEY_B, true)
	t = _estacao.terminal
	Configuracoes.perfil_ativo = "Filhote"
	t.missao_aberta.emit({"titulo": "The First Boot", "objetivos": ["a", "b", "c", "d", "e"], "validavel": true})
	conferir(_estacao.objetivo.dica.visible, "Filhote recebe o primeiro auxílio automaticamente")
	Configuracoes.perfil_ativo = "Explorador"
	var estudo := _estacao._bancada.estudo
	var primeira := estudo.proxima_dica()
	conferir(estudo.proxima_dica() != primeira, "Explorador avança as dicas")
	Configuracoes.perfil_ativo = "Veterano"
	var pista := estudo.proxima_dica()
	conferir(estudo.proxima_dica() == pista, "Veterano recebe uma pista sob demanda")
	var resultado := {"missao": t.missao, "objetivos": [true, false, false, false, false], "completa": false,
		"sondas": {"arquivo-1": false, "pasta-1": true}}
	t.validacao.emit(resultado)
	conferir(_estacao.objetivo.atual.text.contains("1/5") and _estacao.objetivo.atual.text.contains("está em ~/treino"),
		"um acerto e o diagnóstico de caminho aparecem na mesma validação")
	conferir(Progresso.carregar(PROGRESSO).etapas_tutorial == [0], "descoberta parcial é salva antes da conclusão")
	t.pediu_purista.emit()
	_apertar(KEY_J, true)
	conferir(_estacao.objetivo.visible and _estacao.objetivo.titulo.text == "Penguin Handbook",
		"Ctrl+Shift+J abre o Handbook também no modo purista")
	conferir(_estacao.objetivo.intro.text.contains("Sintaxe: echo") and not _estacao.objetivo.intro.text.contains("cd CAMINHO"),
		"o Handbook exibe apenas os conceitos desbloqueados")
	_apertar(KEY_PAGEDOWN, true)
	_apertar(KEY_J, true)
	conferir(not _estacao.objetivo.visible, "o atalho também fecha o Handbook purista")
	t.pediu_purista.emit()
	var idioma := Configuracoes.idioma_ativo
	Configuracoes.idioma_ativo = "en"
	var manual := ColecaoHandbook.leitura(_estacao.progresso.conceitos_descobertos)
	conferir(manual.contains("Example: echo farol") and manual.contains("wc -l < sinal.txt") and manual.contains("echo farol > sinal.txt"),
		"as fichas têm exemplos em inglês")
	conferir(TraducoesMissao.aplicar(t.missao, {"objetivos": ["a", "b", "c", "d", "e"]})["objetivos"][0].begins_with("Type"),
		"o objetivo traduzido usa o mesmo manifesto")
	Configuracoes.idioma_ativo = idioma
	Configuracoes.perfil_ativo = "Explorador"
	resultado["objetivos"] = [true, true, true, true, true]
	resultado["checkpoint_pendente"] = true
	t.validacao.emit(resultado)
	conferir(not _estacao.progresso.completa(t.missao), "a conquista espera o checkpoint")
	resultado.erase("checkpoint_pendente")
	resultado["completa"] = true
	t.validacao.emit(resultado)
	conferir(Progresso.carregar(PROGRESSO).completa(t.missao) and _estacao.missao_atual() == "who-am-i",
		"concluir The First Boot entrega a próxima missão sem concluí-la")
	_apertar(KEY_N, true)
	conferir(_estacao.terminal.missao == "who-am-i", "Ctrl+Shift+N abre Who Am I? após o prólogo")
	_apertar(KEY_F10)
	_estacao._comemorar.limpar()


func _conferir_checkpoint_falho(t: TerminalVivo) -> void:
	t.validacao.emit({"missao": t.missao, "objetivos": [true, true], "completa": false, "checkpoint_pendente": true})
	conferir(_estacao._comemorar.text.contains("Guardando") and not _estacao.progresso.completa(t.missao),
		"checkpoint em andamento avisa o jogador sem registrar conquista")
	t.validacao.emit({"missao": t.missao, "objetivos": [true, true], "completa": false, "erro_checkpoint": "limite"})
	conferir(_estacao.objetivo.lista.text.count("✓") == 2 and not _estacao.progresso.completa(t.missao),
		"falha no checkpoint mantém os objetivos visíveis sem registrar a conquista")
	conferir(_estacao._comemorar.text.contains("Falhou ao guardar"), "o jogador recebe feedback sobre a gravação")


func _conferir_continuidade() -> void:
	conferir(_estacao.objetivo.proxima.visible and _estacao.objetivo.proxima.text.contains("Ctrl+Shift+N") and
		_estacao.objetivo.atual.text.contains("The Forgotten Manual"), "o painel anuncia o próximo destino e o atalho")
	_apertar(KEY_N, true)
	conferir(_estacao.terminal.missao == "forgotten-manual" and _estacao.roteador.no_terminal()
		and _estacao.objetivo.intro.text.contains("man ls"), "a segunda missão abre com instruções a partir do terminal")

func _conferir_observacao_inconclusiva(t: TerminalVivo) -> void:
	_estacao._comemorar.limpar()
	t.validacao.emit({"missao": t.missao, "objetivos": [false, false], "observados": [false, true], "completa": false})
	conferir(_estacao.objetivo.lista.text.count("✓") == 1, "o painel conserva o objetivo durante uma leitura inconclusiva")
	t.validacao.emit({"missao": t.missao, "objetivos": [true, false], "observados": [true, true], "completa": false})
	conferir(not _estacao._comemorar.ocupado(), "confirmar novamente o mesmo estado não repete o aviso")


func _conferir_validacoes_invalidas(t: TerminalVivo) -> void:
	var base := {"missao": t.missao, "objetivos": [true, true], "completa": true}
	for alteracao in [
		{"missao": "silent-radio"},
		{"objetivos": [true]},
		{"objetivos": [true, "true"]},
		{"objetivos": [true, false]},
		{"completa": "true"},
		{"observados": [true, false]},
	]:
		t.validacao.emit(base.merged(alteracao, true))
	conferir(not _estacao.progresso.completa(t.missao), "validações incoerentes não concedem a conquista")
	conferir(_estacao.objetivo.lista.text.count("✓") == 0 and not _estacao._comemorar.ocupado(),
		"validações incoerentes não alteram o painel nem geram avisos")


func _conferir_radio(j: Pinguim) -> void:
	var t := _estacao.terminal
	var radio := _estacao._radio
	conferir(radio.objeto != null and radio.consultar().contains("desconhecido"), "rádio interativo começa desconhecido")
	_estacao.sair_do_terminal()
	_estacao.abrir_terminal(t.missao)
	_apertar(KEY_F11)
	t._ao_receber({"tipo": "sessao_aberta", "sessao": 7, "titulo": "The Silent Radio",
		"objetivos": ["Extrair", "Contar", "Identificar", "Corrigir frequência"]})
	_validar_radio(t, false)
	conferir(radio.objeto.luz.color == Objeto.LUZ_TRANCADO, "indicador vermelho quando o rádio está sem sinal")
	t._ao_receber({"tipo": "validacao", "missao": t.missao, "sessao": t.sessao,
		"objetivos": [true, true, true, true], "observados": [true, true, true, true],
		"sondas": {"portadora": true}, "completa": false, "checkpoint_pendente": true})
	conferir(radio.consultar().contains("recuperando"), "uma leitura nominal atualiza o rádio durante o checkpoint")
	_validar_radio(t, true)
	conferir(radio._vinheta.visible and radio.objeto.luz.color == Objeto.LUZ_LIBERADO and not _estacao.progresso.completa(t.missao),
		"a frequência restaura o rádio antes que o relatório esteja pronto")
	conferir(not radio.aviso.visible and _estacao._fala_pendente.contains("Técnico: ouvi a base"),
		"a vinheta não disputa espaço com o aviso e a fala do técnico espera a conversa")
	_validar_radio(t, true, true)
	_apertar(KEY_F10)
	_validar_radio(t, false)
	conferir(radio.objeto.luz.color == Objeto.LUZ_TRANCADO and radio.aviso.text.contains("Rádio sem sinal"),
		"corromper a configuração derruba o rádio mesmo com o terminal escondido")
	conferir(Progresso.carregar(PROGRESSO).completa(t.missao), "a queda mantém a conquista no save")
	var antes := j.position
	j.position = Estacao.centro(radio.objeto.dados["celula"] + Vector2i.DOWN)
	conferir(_estacao.interagir() == "radio" and _estacao.fala_visivel().contains("sem sinal"),
		"interagir com o rádio mostra o estado atual")
	_estacao.fechar_fala()
	j.position = antes
	_validar_radio(t, true)
	_validar_radio(t, true)
	conferir(radio.objeto.luz.color == Objeto.LUZ_LIBERADO, "restaurar a frequência volta a ligar o rádio")
	_conferir_dupla(t, j)
	_estacao.abrir_terminal(t.missao)


func _conferir_dupla(crt: TerminalVivo, j: Pinguim) -> void:
	var radio := _estacao._radio
	j.position = Estacao.centro(_estacao.mapa.aurora)
	conferir(_estacao.interagir() == "aurora" and _estacao.fala_visivel().contains("listar.sh"),
		"Aurora explica a atividade paralela")
	j.position = Estacao.centro(_estacao.mapa.inicio)
	_estacao._process(1.0)
	conferir(_estacao.fala_visivel().contains("listar.sh") and not _estacao.objetivo.visible,
		"a fala continua legível até fechar, com o HUD da missão escondido")
	_estacao.fechar_fala()
	conferir(_interagir_com_bancada("pc-edicao") == "pc-edicao", "bancada de Edição interativa")
	var edicao := _estacao.terminal
	var cliente := edicao.cliente
	_apertar(KEY_F10)
	conferir(_interagir_com_bancada("pc-revisao") == "pc-revisao", "bancada de Revisão interativa")
	var revisao := _estacao.terminal
	conferir(revisao.cliente == cliente and crt.cliente == cliente, "as três bancadas usam o mesmo cliente")
	var contexto := {"tipo": "sessao_aberta", "missao": Estacao.REVISAO, "titulo": Estacao.TITULO_REVISAO,
		"objetivos": ["Entregar", "Revisar"], "dicas": ["um", "dois"]}
	cliente.mensagem_recebida.emit(contexto.merged({"sessao": 31, "terminal": "pc-edicao", "papel": "Edição", "usuario": "penguin"}))
	conferir(edicao.sessao == 31 and revisao.sessao == 0 and not _estacao.objetivo.titulo.text.contains("penguin"),
		"o contexto atrasado vai apenas à bancada de origem")
	cliente.mensagem_recebida.emit(contexto.merged({"sessao": 32, "terminal": "pc-revisao", "papel": "Revisão", "usuario": "visitante"}))
	conferir(_estacao.objetivo.titulo.text.contains("Revisão · visitante"), "o painel identifica a conta de revisão")
	_conferir_dica("revisão", "Dica 1 de 2: um")
	_validar_radio(crt, false)
	conferir(radio.objeto.luz.color == Objeto.LUZ_TRANCADO, "o rádio recebe atualizações durante a revisão")
	cliente.mensagem_recebida.emit({"tipo": "grade", "sessao": 31, "conteudo": []})
	cliente.mensagem_recebida.emit({"tipo": "validacao", "sessao": 31, "missao": Estacao.REVISAO,
		"objetivos": [true, true], "completa": true})
	conferir(_estacao.progresso.completa(Estacao.REVISAO) and Progresso.carregar(PROGRESSO).completa(Estacao.REVISAO),
		"a validação de uma bancada escondida salva a conquista")
	conferir(_estacao.objetivo.lista.text.count("✓") == 2 and _estacao.objetivo.titulo.text.contains("visitante"),
		"a validação de outro PC atualiza o estudo compartilhado e preserva a identidade do painel")
	_apertar(KEY_F10)
	j.position = Estacao.centro(_estacao.mapa.aurora)
	conferir(_estacao.interagir() == "aurora" and _estacao.fala_visivel().contains("Recebi o relatório"), "Aurora reconhece a entrega")
	_estacao.fechar_fala()
	_interagir_com_bancada("pc-edicao")
	conferir(_estacao.terminal == edicao and edicao.sessao == 31 and edicao.grade.get("sessao") == 31,
		"ao voltar, o PTY e a grade continuam na bancada de edição")
	conferir(_estacao.objetivo.lista.text.count("✓") == 2, "os objetivos foram atualizados na origem")
	_conferir_dica("edição", "Dica 2 de 2: dois")
	cliente.mensagem_recebida.emit({"tipo": "sessao_encerrada", "sessao": 32})
	conferir(_estacao.terminal == edicao and edicao.visible, "o encerramento de outro PC não fecha a bancada atual")
	_apertar(KEY_F10)
	_interagir_com_bancada("pc-revisao")
	conferir(_estacao.terminal != revisao and _estacao.terminal.sessao == 0, "a revisão pode abrir um novo PTY")
	_apertar(KEY_F10)


func _interagir_com_bancada(identidade: String) -> String:
	for pc in _estacao.mapa.objetos_da("terminal"):
		if pc["interacao"] == identidade:
			_estacao.jogador.position = Estacao.centro(pc["celula"] + Vector2i.DOWN)
			return _estacao.interagir()
	return ""


func _validar_radio(terminal: TerminalVivo, funciona: bool, completa := false) -> void:
	terminal._ao_receber({"tipo": "validacao", "missao": terminal.missao, "sessao": terminal.sessao,
		"objetivos": [completa, completa, completa, funciona], "observados": [true, true, true, true],
		"completa": completa})


func _portao(celula: Vector2i) -> Objeto:
	for filho in _estacao.get_children():
		if filho is Objeto and filho.dados["categoria"] == "portao" and filho.dados["celula"] == celula:
			return filho
	return null


func _painel() -> Objeto:
	for filho in _estacao.get_children():
		if filho is Objeto and filho.dados["categoria"] == "painel":
			return filho
	return null


func _tecla(codigo: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = codigo
	e.keycode = codigo
	e.pressed = true
	return e


func _apertar(codigo: Key, modificadores := false) -> void:
	var tecla := _tecla(codigo)
	tecla.ctrl_pressed = modificadores
	tecla.shift_pressed = modificadores
	root.push_input(tecla)
	tecla = tecla.duplicate()
	tecla.pressed = false
	root.push_input(tecla)


func _ir(celula: Vector2i, direcao: Vector2) -> void:
	var j := _estacao.jogador
	j.entrada = Vector2.ZERO
	j.position = Estacao.centro(celula)
	j.velocity = Vector2.ZERO
	j.entrada = direcao


## Uma célula de chão com mar logo ao lado (e chão atrás, para o teste ter onde ficar): [célula, passo].
func _beira_do_mar() -> Array:
	var mapa := _estacao.mapa
	for y in range(2, mapa.altura - 2):
		for x in range(2, mapa.largura - 2):
			var c := Vector2i(x, y)
			if not mapa.andavel(c):
				continue
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if mapa.e_alto(c + d) and mapa.bioma(c + d) == GeradorMapa.MAR and mapa.e_alto(c + d * 2) and mapa.andavel(c - d):
					return [c, d]
	return [Vector2i(-1, -1), Vector2i.ZERO]


## Direção da porta para o lado que não é a sala trancada.
func _lado_de_fora(porta: Vector2i, sala: Rect2i) -> Vector2i:
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if not sala.has_point(porta + d) and _estacao.mapa.andavel(porta + d):
			return d
	return Vector2i.ZERO


func _proxima() -> void:
	_etapa += 1
	_quadros = 0
