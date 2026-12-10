extends SceneTree
## Testes de unidade do frontend: godot --headless --path apps/godot --script res://testes/rodar.gd
## Sai com 0 se tudo passou e 1 se algo falhou.

var _falhas := 0


func _initialize() -> void:
	_testar_cliente()
	_testar_atualizacao()
	_testar_teclas()
	_testar_mensagens()
	_testar_grade()
	_testar_rolagem()
	_testar_selecao()
	_testar_modo_selecao()
	_testar_busca()
	_testar_terminal_vivo()
	_testar_pinguins()
	_testar_tiles()
	_testar_gerador()
	_testar_roteador()
	_testar_aviso()
	_testar_eventos()
	_testar_saves()
	print("godot: ", "todas as verificações passaram" if _falhas == 0 else "%d falha(s)" % _falhas)
	quit(0 if _falhas == 0 else 1)


func conferir(certo: bool, mensagem: String) -> void:
	if not certo:
		_falhas += 1
		printerr("FALHOU: ", mensagem)


func _tecla(codigo: Key, unicode: int = 0, ctrl := false, shift := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = codigo
	e.physical_keycode = codigo
	e.unicode = unicode
	e.ctrl_pressed = ctrl
	e.shift_pressed = shift
	return e


func _testar_atualizacao() -> void:
	conferir(Atualizacao.mais_nova("v0.3.0", "v0.2.0"), "0.3.0 é mais nova que 0.2.0")
	conferir(Atualizacao.mais_nova("v0.10.0", "0.9.9"), "compara número a número, não texto")
	conferir(Atualizacao.mais_nova("v1.0", "v0.9.9"), "partes faltando contam como zero")
	conferir(not Atualizacao.mais_nova("v0.2.0", "v0.2.0"), "a mesma versão não é nova")
	conferir(not Atualizacao.mais_nova("v0.1.9", "v0.2.0"), "uma versão velha não é nova")
	conferir(not Atualizacao.mais_nova("nightly", "v0.2.0"), "tag que não é versão nunca é nova")
	conferir(Atualizacao.mais_nova("v0.3.0-beta", "v0.2.0"), "sufixo depois do hífen é ignorado")
	conferir(Atualizacao.tag_da_resposta('{"tag_name": "v0.3.0", "name": "x"}') == "v0.3.0", "lê a tag do release")
	conferir(Atualizacao.tag_da_resposta("<html>") == "", "resposta estranha não vira tag")


func _testar_cliente() -> void:
	conferir(ClienteLabd.caminho_linux("/home/x", true) == "/home/x/.local/share/terminal-heroes/labd", "jogo exportado no Linux: labd instalado")
	conferir(ClienteLabd.caminho_linux("/home/x", false) in [ProjectSettings.globalize_path("res://").path_join("../../build/libs/labd/labd").simplify_path(), "/home/x/.local/share/terminal-heroes/labd"], "editor: labd do repositório, se compilado")
	var pasta := ProjectSettings.globalize_path("user://teste-distro")
	DirAccess.make_dir_recursive_absolute(pasta.path_join("jogo"))
	conferir(ClienteLabd.distro_do_wsl(pasta.path_join("jogo")) == "", "sem arquivo do instalador, a distribuição padrão do WSL")
	var gravado := FileAccess.open(pasta.path_join("wsl-distro"), FileAccess.WRITE)
	gravado.store_string("Ubuntu-24.04\r\n")
	gravado.close()
	conferir(ClienteLabd.distro_do_wsl(pasta.path_join("jogo")) == "Ubuntu-24.04", "a distribuição que o instalador escolheu")
	gravado = FileAccess.open(pasta.path_join("wsl-distro"), FileAccess.WRITE)
	gravado.store_string("--exec rm")
	gravado.close()
	conferir(ClienteLabd.distro_do_wsl(pasta.path_join("jogo")) == "", "arquivo estranho não vira argumento do wsl.exe")
	DirAccess.remove_absolute(pasta.path_join("wsl-distro"))
	DirAccess.remove_absolute(pasta.path_join("jogo"))
	DirAccess.remove_absolute(pasta)
	var linux := ClienteLabd.comando("Linux", "/x/labd")
	conferir(linux == PackedStringArray(["/x/labd", "servir"]), "no Linux, o labd roda direto")
	var wsl := ClienteLabd.comando("Windows", ClienteLabd.LABD_NO_WSL)
	conferir(wsl == PackedStringArray(["wsl.exe", "--cd", "~", "--exec", ClienteLabd.LABD_NO_WSL, "servir"]), "no Windows, o labd roda pelo WSL sem shell")
	var distro := ClienteLabd.comando("Windows", "/x/labd", "Debian")
	conferir(distro.slice(0, 3) == PackedStringArray(["wsl.exe", "--distribution", "Debian"]), "a distribuição do WSL pode ser escolhida")
	conferir(ClienteLabd.comando("Windows", "C:/x/labd.exe")[0] == "C:/x/labd.exe", "um .exe roda direto no Windows")


func _testar_teclas() -> void:
	var enter := ProtocoloLabd.teclar(1, _tecla(KEY_ENTER))
	conferir(enter.get("tecla") == "Enter" and enter.get("sessao") == 1, "Enter vira tecla")
	var ctrl_c := ProtocoloLabd.teclar(1, _tecla(KEY_C, 0, true))
	conferir(ctrl_c.get("tecla") == "c" and ctrl_c.get("modificadores") == ["ctrl"], "Ctrl+C vira tecla c com ctrl")
	var letra := ProtocoloLabd.teclar(1, _tecla(KEY_L, "l".unicode_at(0)))
	conferir(letra.get("texto") == "l" and not letra.has("tecla"), "letra vira texto")
	var acento := ProtocoloLabd.teclar(1, _tecla(KEY_NONE, "é".unicode_at(0)))
	conferir(acento.get("texto") == "é", "acento vira texto")
	var seta := ProtocoloLabd.teclar(2, _tecla(KEY_UP, 0, false, true))
	conferir(seta.get("tecla") == "Up" and seta.get("modificadores") == ["shift"], "Shift+seta")
	var solta := _tecla(KEY_A, "a".unicode_at(0))
	solta.pressed = false
	conferir(ProtocoloLabd.teclar(1, solta).is_empty(), "soltar tecla não envia nada")
	conferir(ProtocoloLabd.teclar(1, _tecla(KEY_SHIFT)).is_empty(), "Shift sozinho não envia nada")


func _testar_mensagens() -> void:
	var linha := ProtocoloLabd.codificar(ProtocoloLabd.abrir_sessao("treino", 80, 24))
	conferir(linha.ends_with("\n") and linha.count("\n") == 1, "uma mensagem por linha")
	var volta := ProtocoloLabd.decodificar(linha.strip_edges())
	conferir(volta.get("missao") == "treino" and int(volta.get("colunas")) == 80, "ida e volta em JSON")
	conferir(ProtocoloLabd.validar("permission-gate") == {"tipo": "validar", "missao": "permission-gate"}, "pedido validar")
	conferir(ProtocoloLabd.reiniciar("permission-gate") == {"tipo": "reiniciar", "missao": "permission-gate"}, "pedido reiniciar")
	var arquivo := "user://teste-rodar-progresso.json"
	var campanha := Progresso.carregar(arquivo)
	conferir(Campanha.proxima(campanha) == "who-am-i", "a campanha começa por Who Am I?")
	campanha.marcar("who-am-i", true)
	campanha.marcar("home-for-everything", true)
	conferir(Campanha.proxima(campanha) == "forgotten-manual" and Campanha.concluidas(campanha) == 2, "a próxima é a primeira não concluída")
	for missao in Campanha.MISSOES:
		campanha.marcar(missao, true)
	conferir(Campanha.proxima(campanha) == Campanha.PORTA, "com tudo concluído, o CRT abre a Permission Gate de novo")
	conferir(Campanha.MISSOES.back() == Campanha.PORTA, "a porta é a última missão")
	for missao in Campanha.MISSOES:
		conferir(Campanha.TITULOS.has(missao) and Campanha.APRESENTACAO.has(missao) and Campanha.PARABENS.has(missao), "%s tem título e falas" % missao)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(arquivo))
	var p := Progresso.carregar(arquivo)
	conferir(not p.completa("permission-gate"), "progresso começa vazio")
	p.marcar("permission-gate", true)
	p.marcar("permission-gate", true)
	var lido := Progresso.carregar(arquivo)
	conferir(lido.completa("permission-gate") and lido.completas.size() == 1, "progresso salvo e lido de volta, sem repetir")
	lido.marcar("permission-gate", false)
	conferir(not Progresso.carregar(arquivo).completa("permission-gate"), "desmarcar também salva")
	var corrompido := FileAccess.open(arquivo, FileAccess.WRITE)
	corrompido.store_string("{nada")
	corrompido.close()
	conferir(Progresso.carregar(arquivo).completas.is_empty(), "arquivo corrompido vira progresso vazio")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(arquivo))
	conferir(ProtocoloLabd.decodificar("lixo").is_empty(), "linha inválida vira {}")
	conferir(ProtocoloLabd.decodificar("[1]").is_empty(), "JSON que não é objeto vira {}")
	conferir(ProtocoloLabd.cor("#00ff00", Color.BLACK) == Color(0, 1, 0), "cor hexadecimal")
	conferir(ProtocoloLabd.cor(null, Color.BLACK) == Color.BLACK, "sem cor usa o padrão")


func _testar_grade() -> void:
	var trechos := [{"c": 0, "t": "penguin@antarctica:~$"}, {"c": 22, "t": "ls"}]
	conferir(GradeTerminal.texto_da_linha(trechos) == "penguin@antarctica:~$ ls", "texto da linha com lacuna")
	var largo := [{"c": 0, "t": "a"}, {"c": 2, "l": 2, "t": "🐧"}, {"c": 4, "t": "b"}]
	conferir(GradeTerminal.texto_da_linha(largo) == "a 🐧b", "caractere largo ocupa duas colunas")
	conferir(GradeTerminal.texto_da_linha([]) == "", "linha vazia")


func _testar_rolagem() -> void:
	var sobe := ProtocoloLabd.rolar(1, -3)
	conferir(sobe == {"tipo": "rolar", "sessao": 1, "linhas": -3}, "rolar para cima")
	conferir(ProtocoloLabd.rolar(1, -99999)["linhas"] == -10000, "rolar limitado a 10.000 linhas")
	conferir(ProtocoloLabd.rolar_ao_fim(2) == {"tipo": "rolar", "sessao": 2, "fim": true}, "rolar ao fim")
	var A := AtalhosTerminal
	conferir(A.acao(_tecla(KEY_PAGEUP, 0, false, true), false) == A.PAGINA_ACIMA, "Shift+PageUp rola uma tela")
	conferir(A.linhas_da_rolagem(A.PAGINA_ACIMA, 24) == -23 and A.linhas_da_rolagem(A.PAGINA_ABAIXO, 24) == 23,
		"uma tela menos uma linha")
	conferir(A.acao(_tecla(KEY_UP, 0, false, true), false) == A.LINHA_ACIMA and A.linhas_da_rolagem(A.LINHA_ABAIXO, 24) == 1,
		"Shift+↑/↓ rolam uma linha")
	conferir(A.linhas_da_rolagem(A.acao(_tecla(KEY_HOME, 0, false, true), false), 24) == -10000, "Shift+Home vai ao topo")
	conferir(A.acao(_tecla(KEY_END, 0, false, true), false) == A.FIM, "Shift+End volta ao fim")
	conferir(A.acao(_tecla(KEY_PAGEUP, 0, false, true), false, false) == "",
		"sem histórico (tela alternativa do Vim e do Less), Shift+PageUp vai ao programa")
	conferir(A.acao(_tecla(KEY_PAGEUP), false) == "", "PageUp sem Shift vai ao programa")
	conferir(A.acao(_tecla(KEY_C, 0, true, true), false) == A.COPIAR, "Ctrl+Shift+C copia")
	conferir(A.acao(_tecla(KEY_C, 0, true), true) == A.COPIAR, "Ctrl+C com seleção copia")
	A.ctrl_c_copia = false
	conferir(A.acao(_tecla(KEY_C, 0, true), true) == "", "Ctrl+C sempre do programa quando o jogador desliga a cópia")
	A.ctrl_c_copia = true
	conferir(A.acao(_tecla(KEY_C, 0, true), false) == "", "Ctrl+C sem seleção continua indo ao programa")
	conferir(A.acao(_tecla(KEY_V, 0, true, true), false) == A.COLAR, "Ctrl+Shift+V cola")
	conferir(A.acao(_tecla(KEY_V, 0, true), false) == "", "Ctrl+V vai ao programa (inserção literal, bloco visual do Vim)")
	conferir(A.acao(_tecla(KEY_F, 0, true, true), false) == A.BUSCAR, "Ctrl+Shift+F procura")
	conferir(A.acao(_tecla(KEY_SPACE, 0, true, true), false) == A.SELECIONAR, "Ctrl+Shift+Espaço seleciona pelo teclado")
	conferir(A.acao(_tecla(KEY_H, 0, true, true), false) == A.REFERENCIA, "Ctrl+Shift+H mostra os atalhos")
	conferir(A.acao(_tecla(KEY_P, 0, true, true), false) == A.PURISTA, "Ctrl+Shift+P alterna o modo purista")
	var altgr := _tecla(KEY_Q, "/".unicode_at(0), true)
	altgr.alt_pressed = true
	conferir(A.acao(altgr, false) == "", "AltGr não é atalho do terminal")
	conferir(ProtocoloLabd.teclar(1, altgr).get("texto") == "/", "AltGr+Q no ABNT2 vira a barra")
	var altgr_c := _tecla(KEY_C, 0, true)
	altgr_c.alt_pressed = true
	conferir(ProtocoloLabd.teclar(1, altgr_c).get("tecla") == "c", "Ctrl+Alt+C sem caractere continua atalho do programa")
	conferir(A.tamanho_fonte(12, A.acao(_tecla(KEY_EQUAL, 0, true), false)) == 14, "Ctrl+= aumenta a letra")
	conferir(A.tamanho_fonte(12, A.acao(_tecla(KEY_EQUAL, 0, true, true), false)) == 14, "Ctrl++ (com Shift) também")
	conferir(A.tamanho_fonte(A.FONTE_MINIMA, A.acao(_tecla(KEY_MINUS, 0, true), false)) == A.FONTE_MINIMA, "Ctrl+- para no mínimo")
	conferir(A.tamanho_fonte(20, A.acao(_tecla(KEY_0, 0, true), false)) == A.FONTE_PADRAO, "Ctrl+0 volta ao normal")
	conferir(A.tamanho_fonte(A.FONTE_MAXIMA, A.AUMENTAR) == A.FONTE_MAXIMA, "a letra tem tamanho máximo")
	_testar_teclas_do_shell()
	conferir(GradeTerminal.no_fim({}), "sem rolagem, no fim")
	conferir(GradeTerminal.no_fim({"rolagem": {"total": 50, "deslocamento": 26, "visivel": 24}}), "no fim do histórico")
	var rolada := {"rolagem": {"total": 50, "deslocamento": 10, "visivel": 24}}
	conferir(not GradeTerminal.no_fim(rolada) and GradeTerminal.deslocamento(rolada) == 10, "vista no histórico")


## As teclas que Bash, Readline, Vim, Nano, Less e Tmux usam nunca são atalho do emulador.
func _testar_teclas_do_shell() -> void:
	var A := AtalhosTerminal
	var do_shell := {
		"Ctrl+C": _tecla(KEY_C, 0, true), "Ctrl+D": _tecla(KEY_D, 0, true), "Ctrl+Z": _tecla(KEY_Z, 0, true),
		"Ctrl+R": _tecla(KEY_R, 0, true), "Ctrl+V": _tecla(KEY_V, 0, true), "Ctrl+B (tmux)": _tecla(KEY_B, 0, true),
		"Ctrl+W": _tecla(KEY_W, 0, true), "Ctrl+O (nano)": _tecla(KEY_O, 0, true), "Ctrl+X": _tecla(KEY_X, 0, true),
		"Ctrl+_": _tecla(KEY_MINUS, 0, true, true), "Tab": _tecla(KEY_TAB), "Shift+Tab": _tecla(KEY_TAB, 0, false, true),
		"Esc": _tecla(KEY_ESCAPE), "↑": _tecla(KEY_UP), "Home": _tecla(KEY_HOME), "End": _tecla(KEY_END),
		"Ctrl+←": _tecla(KEY_LEFT, 0, true), "Ctrl+Espaço": _tecla(KEY_SPACE, 0, true), "PageDown": _tecla(KEY_PAGEDOWN),
	}
	for nome in do_shell:
		conferir(A.acao(do_shell[nome], false) == "", nome + " vai ao programa")
		conferir(not ProtocoloLabd.teclar(1, do_shell[nome]).is_empty(), nome + " vira um pedido teclar")
	conferir(A.acao(_tecla(KEY_UP, 0, false, true), false, false) == "", "Shift+↑ na tela alternativa vai ao programa")
	var mods := func(e: InputEventKey) -> Dictionary: return ProtocoloLabd.teclar(1, e)
	conferir(mods.call(_tecla(KEY_MINUS, 0, true, true)).get("tecla") == "_", "Ctrl+_ chega como Ctrl+_ (desfazer)")
	conferir(mods.call(_tecla(KEY_SPACE, 0, true)).get("tecla") == "Space", "Ctrl+Espaço chega como NUL (marca)")
	conferir(mods.call(_tecla(KEY_BACKSLASH, 0, true)).get("tecla") == "\\", "Ctrl+\\ chega (SIGQUIT)")
	conferir(mods.call(_tecla(KEY_SPACE, " ".unicode_at(0))).get("texto") == " ", "Espaço sem Ctrl é texto")
	var cedilha := _tecla(KEY_SEMICOLON, "ç".unicode_at(0))
	conferir(mods.call(cedilha).get("texto") == "ç", "ç do ABNT2 vai como texto")
	var til := _tecla(KEY_A, "ã".unicode_at(0))
	conferir(mods.call(til).get("texto") == "ã", "tecla morta já composta (~ + a) vai como texto")


func _testar_modo_selecao() -> void:
	var m := ModoSelecao.new()
	var grade := {"colunas": 20, "linhas": 4, "rolagem": {"total": 40, "deslocamento": 36, "visivel": 4},
		"cursor": {"linha": 3, "coluna": 2, "visivel": true}, "conteudo": [[], [], [], []]}
	m.entrar(grade)
	conferir(m.ativo and m.cursor == Vector2i(2, 39), "seleção começa no cursor do shell")
	conferir(m.tecla(_tecla(KEY_K)).is_empty() and m.cursor.y == 38, "k sobe sem rolar enquanto visível")
	conferir(m.tecla(_tecla(KEY_V)).is_empty() and m.marcando, "v começa a marcar")
	m.tecla(_tecla(KEY_K))
	m.tecla(_tecla(KEY_K))
	var efeito := m.tecla(_tecla(KEY_K))
	conferir(efeito.get("rolar") == -1 and m.cursor.y == 35, "passar do topo da vista rola o histórico")
	m.tecla(_tecla(KEY_4, "$".unicode_at(0), false, true))
	conferir(m.cursor.x == 19, "$ vai ao fim da linha")
	m.tecla(_tecla(KEY_0, "0".unicode_at(0)))
	conferir(m.cursor.x == 0, "0 vai ao começo da linha")
	efeito = m.tecla(_tecla(KEY_Y))
	conferir(efeito.get("copiar") == [Vector2i(0, 35), Vector2i(2, 38)] and not m.ativo, "y copia a marca e sai")
	m.entrar(grade)
	efeito = m.tecla(_tecla(KEY_G))
	conferir(m.cursor == Vector2i(0, 0) and efeito.get("rolar") == -36, "g vai ao topo do histórico")
	efeito = m.tecla(_tecla(KEY_G, 0, false, true))
	conferir(m.cursor.y == 39 and efeito.get("rolar") == 36, "G volta ao fim")
	m.tecla(_tecla(KEY_SPACE))
	conferir(m.tecla(_tecla(KEY_ESCAPE)).is_empty() and m.ativo and not m.marcando, "Esc com marca só desfaz a marca")
	conferir(m.tecla(_tecla(KEY_ESCAPE)).get("sair") == true and not m.ativo, "Esc sem marca sai")
	m.entrar(grade)
	conferir(m.tecla(_tecla(KEY_ENTER)).get("copiar") == [Vector2i(0, 39), Vector2i(19, 39)], "Enter sem marca copia a linha")
	var linhas := ["linha 10 abc", "linha 11", "linha 12 fim"]
	conferir(GradeTerminal.texto_do_trecho(linhas, 10, Vector2i(6, 10), Vector2i(7, 12)) == "10 abc\nlinha 11\nlinha 12",
		"texto além da tela vem do trecho do labd")
	conferir(GradeTerminal.selecao_visivel(grade, Vector2i(0, 37), Vector2i(3, 39)), "seleção na tela")
	conferir(not GradeTerminal.selecao_visivel(grade, Vector2i(0, 30), Vector2i(3, 39)), "seleção que passa da tela")


func _testar_busca() -> void:
	conferir(ProtocoloLabd.buscar(1, "erro") == {"tipo": "buscar", "sessao": 1, "texto": "erro", "para_cima": true}, "pedido buscar")
	conferir(ProtocoloLabd.buscar(1, "a".repeat(300))["texto"].length() == 256, "termo limitado a 256")
	conferir(ProtocoloLabd.trecho(1, -3, 5) == {"tipo": "trecho", "sessao": 1, "de": 0, "ate": 5}, "pedido trecho")
	conferir(BuscaTerminal.texto_do_contador({"texto": "x", "linha": 4, "indice": 3, "total": 12}) == "3 de 12", "contador")
	conferir(BuscaTerminal.texto_do_contador({"texto": "x", "linha": -1}) == "nada", "sem ocorrência")
	conferir(BuscaTerminal.texto_do_contador({}) == "", "sem termo, sem contador")


func _testar_selecao() -> void:
	var celulas := GradeTerminal.celulas_da_linha([{"c": 0, "t": "a"}, {"c": 2, "l": 2, "t": "🐧"}], 5)
	conferir(celulas == PackedStringArray(["a", " ", "🐧", "", " "]), "células com caractere largo")
	var grade := {
		"colunas": 12, "linhas": 3,
		"rolagem": {"total": 103, "deslocamento": 100, "visivel": 3},
		"conteudo": [
			[{"c": 0, "t": "$ ls"}],
			[{"c": 0, "t": "radio.txt"}, {"c": 10, "t": "x"}],
			[{"c": 0, "t": "$"}],
		],
	}
	conferir(GradeTerminal.texto_selecionado(grade, Vector2i(2, 100), Vector2i(3, 100)) == "ls", "seleção numa linha")
	conferir(GradeTerminal.texto_selecionado(grade, Vector2i(4, 101), Vector2i(2, 100)) == "ls\nradio",
		"seleção de trás para a frente, em duas linhas")
	conferir(GradeTerminal.texto_selecionado(grade, Vector2i(0, 102), Vector2i(11, 102)) == "$",
		"espaços à direita removidos")
	conferir(GradeTerminal.texto_selecionado(grade, Vector2i(0, 90), Vector2i(3, 100)) == "$ ls",
		"linhas fora da vista ficam de fora")
	conferir(GradeTerminal.palavra(grade["conteudo"][1], 12, 3) == Vector2i(0, 8), "clique duplo pega a palavra")
	conferir(GradeTerminal.palavra(grade["conteudo"][1], 12, 9) == Vector2i(9, 9), "clique duplo no espaço")


func _testar_pinguins() -> void:
	var casos := {
		Vector2(0, 1): "sul", Vector2(1, 1): "sudeste", Vector2(1, 0): "leste", Vector2(1, -1): "nordeste",
		Vector2(0, -1): "norte", Vector2(-1, -1): "noroeste", Vector2(-1, 0): "oeste", Vector2(-1, 1): "sudoeste",
		Vector2(1, 0.2): "leste",
	}
	for vetor in casos:
		var achou: String = Pinguins.DIRECOES[Pinguins.direcao_de(vetor)]
		conferir(achou == casos[vetor], "direção de %s: %s, esperava %s" % [vetor, achou, casos[vetor]])
	for personagem in Pinguins.PERSONAGENS:
		var frames := Pinguins.quadros(personagem)
		conferir(frames.get_animation_names().size() == 16, "%s: 16 animações" % personagem)
		conferir(frames.get_frame_count("parado_sul") == 1 and frames.get_frame_count("andar_oeste") == 8,
			"%s: 1 quadro parado e 8 andando" % personagem)
		var quadro: AtlasTexture = frames.get_frame_texture("andar_norte", 7)
		conferir(quadro.region == Rect2(8 * 64, 4 * 64, 64, 64), "%s: recorte da folha" % personagem)
	conferir(Pinguins.quadros("peng-000") == Pinguins.quadros("peng-000"), "SpriteFrames em cache")
	var reto := Pinguim.velocidade_para(Vector2(1, 0), 80.0)
	var diagonal := Pinguim.velocidade_para(Vector2(1, 1), 80.0)
	conferir(is_equal_approx(reto.length(), 80.0) and is_equal_approx(diagonal.length(), 80.0), "diagonal normalizada")
	conferir(Pinguim.velocidade_para(Vector2(0.5, 0), 80.0) == Vector2(40, 0), "analógico pela metade anda devagar")
	var pontos := [Vector2(0, 0), Vector2(20, 0), Vector2(100, 0)]
	conferir(Estacao.mais_proximo(Vector2(15, 0), pontos, 30.0) == 1, "interativo mais próximo")
	conferir(Estacao.mais_proximo(Vector2(60, 0), pontos, 30.0) == -1, "nada ao alcance")
	Controles.registrar()
	Controles.registrar() # duas vezes não duplica
	conferir(InputMap.action_get_events("interagir").size() == 2, "interagir com E e espaço")
	var corrida: InputEventKey = InputMap.action_get_events("correr")[0]
	conferir(corrida.physical_keycode == KEY_SHIFT, "correr com Shift")
	var p := Pinguim.new()
	conferir(p.velocidade_correndo > p.velocidade * 1.5, "correndo é bem mais rápido que andando")
	p.free()


func _testar_tiles() -> void:
	var tudo := GerenciadorTiles.mascara(func(_dx: int, _dy: int) -> bool: return true)
	conferir(tudo == 255, "todos os vizinhos ligados: 255")
	var so_cantos := GerenciadorTiles.mascara(func(dx: int, dy: int) -> bool: return dx != 0 and dy != 0)
	conferir(so_cantos == 0, "canto sem as duas arestas não conta")
	var norte_leste := GerenciadorTiles.mascara(func(dx: int, dy: int) -> bool: return Vector2i(dx, dy) in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(1, -1)])
	conferir(norte_leste == GerenciadorTiles.N | GerenciadorTiles.L | GerenciadorTiles.NE, "N + L + NE")
	var solta := GerenciadorTiles.poligono(0)
	conferir(solta[0] == Vector2(-12, -12) and solta[2] == Vector2(12, 12), "peça solta encolhe 4 px de cada lado")
	var corredor := GerenciadorTiles.poligono(GerenciadorTiles.O | GerenciadorTiles.L)
	conferir(corredor[0] == Vector2(-16, -12) and corredor[2] == Vector2(16, 12), "ligada dos lados encosta nos vizinhos")
	var t := GerenciadorTiles.carregar()
	conferir(t == GerenciadorTiles.carregar(), "gerenciador em cache")
	conferir(t.nomes.size() == 8, "8 tilesets")
	for nome in t.nomes:
		var dados: Dictionary = t.dados["tilesets"][nome]
		conferir(dados["blob"].size() == 47, "%s: as 47 máscaras do blob" % nome)
		conferir(dados["cheio"].size() > 1 and dados["vazio"].size() > 1, "%s: variações giradas do cheio e do vazio" % nome)
		conferir(not t.solido(nome, false), "%s: terreno baixo é chão" % nome)
	conferir(t.tipo("deep-dark-blue", true) == "agua" and t.solido("deep-dark-blue", true), "mar é água e colide")
	conferir(t.tipo("cold-blue-grey", true) == "parede", "bloco de aço é parede")
	var c := Vector2i(5, 9)
	conferir(t.peca("antartic-field", false, 0, c) == t.peca("antartic-field", false, 0, c), "a mesma célula, a mesma variação")
	var variadas := {}
	for x in 40:
		variadas[t.peca("antartic-field", false, 0, Vector2i(x, 3))] = true
	conferir(variadas.size() > 2, "o chão usa várias variações (%d)" % variadas.size())
	var fonte := t.tileset.get_source(t.fonte("deep-dark-blue")) as TileSetAtlasSource
	var cheio := t.peca("deep-dark-blue", true, 255, c)
	conferir(fonte.get_tile_data(cheio, 0).get_collision_polygons_count(0) == 1, "água cheia tem colisão")
	var vazio := t.peca("deep-dark-blue", false, 0, c)
	conferir(fonte.get_tile_data(vazio, 0).get_collision_polygons_count(0) == 0, "gelo da beira não colide")
	conferir(fonte.get_tile_data(vazio, 0).get_custom_data("tipo") == "chao", "tipo guardado na peça")


func _testar_gerador() -> void:
	var a := GeradorMapa.gerar(7)
	var b := GeradorMapa.gerar(7)
	conferir(a.alto == b.alto and a.biomas == b.biomas and a.objetos.size() == b.objetos.size(), "a mesma semente gera o mesmo mapa")
	conferir(GeradorMapa.gerar(8).alto != a.alto, "outra semente, outro mapa")
	for semente in [1, 2, 3, 7, 42, 1234]:
		var m := GeradorMapa.gerar(semente)
		conferir(GeradorMapa.salas_inalcancaveis(m).is_empty(), "semente %d: toda sala aberta é alcançável" % semente)
		conferir(m.andavel(m.inicio), "semente %d: o início é chão" % semente)
		conferir(m.objetos_da("crt").size() == 1, "semente %d: um CRT" % semente)
		var alcance := m.alcancaveis(m.inicio)
		var crt: Vector2i = m.objetos_da("crt")[0]["celula"]
		conferir(alcance.has(crt + Vector2i.DOWN), "semente %d: dá para chegar na frente do CRT" % semente)
		conferir(alcance.has(m.npc), "semente %d: dá para chegar no NPC" % semente)
		conferir(not m.sala("servidor").is_empty() and not m.objetos_da("portao").is_empty(), "semente %d: servidor trancado" % semente)
		for portao in m.objetos_da("portao"):
			var c: Vector2i = portao["celula"]
			var de_lado := m.e_alto(c + Vector2i.UP) and m.e_alto(c + Vector2i.DOWN)
			conferir(portao["vertical"] == de_lado, "semente %d: portão de lado só em parede vertical" % semente)
		for borda in [Vector2i(0, 0), Vector2i(m.largura - 1, m.altura - 1)]:
			conferir(m.e_alto(borda) and m.bioma(borda) == GeradorMapa.MAR, "semente %d: mar na borda" % semente)
		for o in m.objetos:
			var cel: Vector2i = o["celula"]
			if o["lugar"] == "parede":
				conferir(m.e_alto(cel), "semente %d: %s na parede" % [semente, o["id"]])
			else:
				conferir(not m.e_alto(cel), "semente %d: %s no chão" % [semente, o["id"]])


func _testar_roteador() -> void:
	Controles.registrar()
	var C := RoteadorEntrada.Contexto
	var r := RoteadorEntrada.new()
	var mudancas: Array = []
	r.mudou.connect(func(a: int, b: int) -> void: mudancas.append([a, b]))
	conferir(r.atual == C.EXPLORACAO and r.movimento_livre() and r.nome() == "Exploration", "começa explorando")
	conferir(r.acao(_tecla(KEY_E)) == "interagir" and r.acao(_tecla(KEY_ESCAPE)) == "pausar", "E interage, Esc pausa")
	conferir(r.acao(_tecla(KEY_F10)) == "" and r.acao(_tecla(KEY_W)) == "", "F10 e andar não são ações do roteador na exploração")
	conferir(r.ir(C.DIALOGO) and not r.movimento_livre(), "diálogo segura o pinguim")
	conferir(r.acao(_tecla(KEY_E)) == "fechar" and r.acao(_tecla(KEY_ESCAPE)) == "fechar", "E ou Esc fecham a fala")
	conferir(r.acao(_tecla(KEY_F12)) == "pausar", "F12 pausa no diálogo")
	conferir(not r.ir(C.TERMINAL_ACOPLADO), "do diálogo não se vai direto ao terminal")
	conferir(r.ir(C.EXPLORACAO) and r.ir(C.TERMINAL_ACOPLADO) and r.no_terminal(), "exploração abre o terminal")
	for tecla in [KEY_E, KEY_ESCAPE, KEY_SPACE, KEY_W, KEY_C]:
		conferir(r.acao(_tecla(tecla)) == "", "no terminal, a tecla %s vai para o shell" % OS.get_keycode_string(tecla))
	conferir(r.acao(_tecla(KEY_F11)) == "terminal_alternar" and r.acao(_tecla(KEY_F10)) == "terminal_sair", "F11 e F10 no terminal")
	conferir(r.acao(_tecla(KEY_F12)) == "pausar", "F12 pausa no terminal")
	conferir(r.acao(_tecla(KEY_F1)) == "dica", "F1 pede uma dica no terminal")
	conferir(r.ir(C.TERMINAL_TELA_CHEIA) and r.nome() == "TerminalFullscreen", "acoplado vai para tela cheia")
	conferir(r.pausar() and r.atual == C.PAUSA and not r.movimento_livre(), "pausa")
	conferir(not r.ir(C.EXPLORACAO), "da pausa só se sai retomando")
	conferir(r.acao(_tecla(KEY_ESCAPE)) == "retomar" and r.acao(_tecla(KEY_F12)) == "retomar", "Esc ou F12 retomam")
	conferir(r.acao(_tecla(KEY_R)) == "reiniciar", "R na pausa reinicia a missão")
	conferir(r.retomar() and r.atual == C.TERMINAL_TELA_CHEIA, "retomar volta ao contexto de antes")
	conferir(not r.retomar(), "retomar sem pausa não faz nada")
	conferir(not r.ir(C.TERMINAL_TELA_CHEIA), "ir para o mesmo contexto não muda")
	var solta := _tecla(KEY_E)
	solta.pressed = false
	conferir(r.acao(solta) == "", "soltar tecla não é ação")
	conferir(mudancas.size() == 6 and mudancas[0] == [C.EXPLORACAO, C.DIALOGO], "sinal a cada mudança (%d)" % mudancas.size())


func _testar_aviso() -> void:
	conferir(Aviso.novos_cumpridos([], [true, false, true]) == [0, 2], "aviso: tudo que já vem cumprido é novo contra o vazio")
	conferir(Aviso.novos_cumpridos([true, false, true], [true, true, true]) == [1], "aviso: só o que acabou de ser cumprido")
	conferir(Aviso.novos_cumpridos([true, true], [false, true]).is_empty(), "aviso: desfazer um objetivo não avisa")
	var aviso := Aviso.new()
	root.add_child(aviso)
	aviso.avisar("✓ um")
	aviso.avisar("✓ dois")
	conferir(aviso.visible and aviso.text == "✓ um" and aviso.ocupado(), "aviso: mostra o primeiro e guarda o segundo")
	aviso._process(Aviso.DURACAO + 0.01)
	conferir(aviso.text == "✓ dois", "aviso: depois do tempo, o próximo da fila")
	aviso._process(Aviso.DURACAO + 0.01)
	conferir(not aviso.visible and not aviso.ocupado(), "aviso: fila vazia, some")
	aviso.free()


func _testar_eventos() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://teste-rodar-eventos.json"))
	var p := Progresso.carregar("user://teste-rodar-eventos.json")
	conferir(EventosMissao.estado(p) == EventosMissao.ESTADO_INICIAL, "eventos: sem progresso, o mundo começa trancado e limpo")
	p.marcar("before-the-storm", true)
	conferir(EventosMissao.estado(p)["clima"] == "tempestade", "eventos: depois do backup, tempestade")
	p.marcar("silent-radio", true)
	conferir(EventosMissao.estado(p)["clima"] == "limpo", "eventos: com o rádio de volta, a tempestade passa")
	conferir(not EventosMissao.estado(p)["servidor_aberto"], "eventos: o servidor só abre com a Permission Gate")
	p.marcar(Campanha.PORTA, true)
	conferir(EventosMissao.estado(p)["servidor_aberto"], "eventos: Permission Gate abre o servidor")
	p.marcar("silent-radio", false)
	conferir(EventosMissao.estado(p)["clima"] == "tempestade", "eventos: reiniciar o rádio traz a tempestade de volta")
	var momento := EventosMissao.de_momento(EventosMissao.acoes("before-the-storm", "missao_concluida"))
	conferir(momento.size() == 2 and momento.all(func(a: Dictionary) -> bool: return a["tipo"] in ["aviso", "fala"]),
		"eventos: só avisos e falas acontecem na hora; o clima é estado")
	conferir(EventosMissao.acoes("silent-radio", "objetivo_concluido", 0).size() == 1, "eventos: objetivo cumprido tem reação própria")
	conferir(EventosMissao.acoes("silent-radio", "objetivo_concluido", 2).is_empty(), "eventos: só o objetivo declarado reage")
	for missao in EventosMissao.EVENTOS:
		conferir(missao in Campanha.MISSOES, "eventos: %s é uma missão da campanha" % missao)


func _testar_saves() -> void:
	var pasta := "user://teste-saves"
	for espaco in range(1, Saves.QUANTOS + 1):
		Saves.apagar(espaco, pasta)
	conferir(not Saves.algum(pasta) and Saves.texto(2, pasta) == "Espaço 2 — vazio", "saves: começa sem jogos")
	var antigo := "user://teste-saves-antigo.json"
	var velho := Progresso.carregar(antigo)
	velho.marcar("who-am-i", true)
	conferir(Saves.migrar(antigo, pasta) and Saves.resumo(1, pasta)["concluidas"] == 1, "saves: o progresso antigo vira o espaço 1")
	conferir(not Saves.migrar(antigo, pasta), "saves: migrar de novo não apaga o espaço 1")
	var caminho := Saves.novo(1, pasta)
	conferir(Saves.resumo(1, pasta)["concluidas"] == 0 and caminho == Saves.caminho(1, pasta), "saves: jogo novo zera o espaço")
	var p := Progresso.carregar(caminho)
	p.marcar("who-am-i", true)
	p.marcar("forgotten-manual", true)
	var r := Saves.resumo(1, pasta)
	conferir(r["concluidas"] == 2 and not str(r["atualizado"]).is_empty(), "saves: o resumo traz missões e quando salvou")
	conferir(Saves.texto(1, pasta).begins_with("Espaço 1 — 2 de %d missões" % Campanha.MISSOES.size()), "saves: texto do espaço")
	Saves.apagar(1, pasta)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(antigo))
	var arquivo := "user://teste-configuracoes.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(arquivo))
	var c := Configuracoes.carregar(arquivo)
	conferir(not c.tela_cheia and c.tamanho_fonte == AtalhosTerminal.FONTE_PADRAO and c.idioma == "pt", "configurações: padrão")
	c.tela_cheia = true
	c.tamanho_fonte = 99
	c.ultimo_espaco = 2
	c.salvar()
	var lida := Configuracoes.carregar(arquivo)
	conferir(lida.tela_cheia and lida.ultimo_espaco == 2, "configurações: salvas e lidas")
	conferir(lida.tamanho_fonte == AtalhosTerminal.FONTE_MAXIMA, "configurações: letra limitada ao máximo")
	lida.aplicar()
	conferir(TerminalVivo.fonte_escolhida == AtalhosTerminal.FONTE_MAXIMA, "configurações: a letra vale para os terminais")
	TerminalVivo.fonte_escolhida = AtalhosTerminal.FONTE_PADRAO
	conferir(lida.estilo_cursor == "bloco" and lida.cursor_pisca and not lida.purista and lida.ctrl_c_copia
		and lida.historico == 10000, "configurações do terminal: padrão")
	lida.estilo_cursor = "barra"
	lida.alto_contraste = true
	lida.ctrl_c_copia = false
	lida.historico = 50000
	lida.salvar()
	Configuracoes.guardar_purista(true, arquivo)
	var terminal_lido := Configuracoes.carregar(arquivo)
	conferir(terminal_lido.estilo_cursor == "barra" and terminal_lido.alto_contraste and terminal_lido.purista
		and not terminal_lido.ctrl_c_copia and terminal_lido.historico == 50000, "configurações do terminal: salvas e lidas")
	terminal_lido.aplicar()
	conferir(TerminalVivo.estilo_cursor == "barra" and TerminalVivo.purista and not AtalhosTerminal.ctrl_c_copia
		and ClienteLabd.historico == 50000, "configurações do terminal: aplicadas")
	conferir(ClienteLabd.comando("Linux", "/x/labd", "", 50000) == PackedStringArray(["/x/labd", "servir", "--historico", "50000"]),
		"histórico fora do padrão vai ao labd")
	Configuracoes.carregar("user://nao-existe.cfg").aplicar() # volta tudo ao padrão para os outros testes
	DirAccess.remove_absolute(ProjectSettings.globalize_path(arquivo))
	var r2 := RoteadorEntrada.new()
	r2.ir(RoteadorEntrada.Contexto.PAUSA)
	conferir(r2.acao(_tecla(KEY_M)) == "menu", "na pausa, M volta ao menu principal")


## Cliente que guarda o que o terminal mandaria ao labd.
class ClienteFalso extends ClienteLabd:
	var enviados: Array = []

	func enviar(mensagem: Dictionary) -> void:
		enviados.append(mensagem)

	func conectado() -> bool:
		return true


func _grade_falsa(total: int, deslocamento: int) -> Dictionary:
	return {"tipo": "grade", "sessao": 1, "colunas": 20, "linhas": 4,
		"rolagem": {"total": total, "deslocamento": deslocamento, "visivel": 4},
		"cursor": {"linha": 3, "coluna": 2, "visivel": true},
		"conteudo": [[{"c": 0, "t": "a"}], [{"c": 0, "t": "b"}], [{"c": 0, "t": "c"}], [{"c": 0, "t": "$"}]]}


## O terminal de verdade, sem labd: o que cada tecla vira no protocolo.
func _testar_terminal_vivo() -> void:
	var t := TerminalVivo.new()
	var falso := ClienteFalso.new()
	t.cliente = falso
	t.conectar_ao_abrir = false
	t.size = Vector2(300, 120)
	root.add_child(t)
	t._ao_receber({"tipo": "sessao_aberta", "sessao": 1})
	t._ao_receber(_grade_falsa(40, 36))
	var ultimo := func() -> Dictionary: return falso.enviados.back() if not falso.enviados.is_empty() else {}
	t._gui_input(_tecla(KEY_C, 0, true))
	conferir(ultimo.call() == {"tipo": "teclar", "sessao": 1, "tecla": "c", "modificadores": ["ctrl"]}, "Ctrl+C chega ao shell")
	t._gui_input(_tecla(KEY_PAGEUP, 0, false, true))
	conferir(ultimo.call() == {"tipo": "rolar", "sessao": 1, "linhas": -3}, "Shift+PageUp rola o histórico")
	t._gui_input(_tecla(KEY_UP, 0, false, true))
	conferir(ultimo.call().get("linhas") == -1, "Shift+↑ rola uma linha")
	t._ao_receber(_grade_falsa(4, 0)) # tela alternativa: nada acima
	t._gui_input(_tecla(KEY_PAGEUP, 0, false, true))
	conferir(ultimo.call().get("tecla") == "PageUp" and ultimo.call().get("modificadores") == ["shift"],
		"na tela alternativa, Shift+PageUp vai ao programa")
	t._ao_receber(_grade_falsa(40, 30))
	t._ao_receber(_grade_falsa(41, 30))
	conferir(t.nova_saida, "saída nova com a vista no histórico acende o aviso")
	t._ao_receber(_grade_falsa(41, 37))
	conferir(not t.nova_saida, "de volta ao fim, o aviso apaga")
	var antes: int = falso.enviados.size()
	t._gui_input(_tecla(KEY_F, 0, true, true))
	conferir(t.busca.visible and falso.enviados.size() == antes, "Ctrl+Shift+F abre a busca sem mandar nada ao shell")
	t.busca.campo.text = "erro"
	t.busca.campo.text_changed.emit("erro")
	conferir(ultimo.call() == {"tipo": "buscar", "sessao": 1, "texto": "erro", "para_cima": true}, "digitar na busca procura")
	t._ao_receber({"tipo": "busca", "sessao": 1, "texto": "erro", "linha": 38, "coluna": 0, "comprimento": 4, "indice": 2, "total": 5})
	conferir(t.busca.contador.text == "2 de 5" and int(t.achado.get("linha", -1)) == 38, "resultado da busca no contador")
	t.busca.fechar()
	conferir(not t.busca.visible and t.achado.is_empty(), "Esc fecha a busca e apaga o destaque")
	t._gui_input(_tecla(KEY_SPACE, 0, true, true))
	conferir(t.modo.ativo, "Ctrl+Shift+Espaço entra na seleção pelo teclado")
	antes = falso.enviados.size()
	t._gui_input(_tecla(KEY_J))
	conferir(falso.enviados.size() == antes, "no modo de seleção, j não vai ao shell")
	t._gui_input(_tecla(KEY_V))
	t._gui_input(_tecla(KEY_G))
	t._gui_input(_tecla(KEY_Y))
	conferir(ultimo.call() == {"tipo": "trecho", "sessao": 1, "de": 0, "ate": 40}, "copiar além da tela pede o trecho ao labd")
	t._ao_receber({"tipo": "trecho", "sessao": 1, "de": 0, "linhas": ["x"]})
	conferir(t._copia_pendente.is_empty() and not t.modo.ativo, "o trecho chegou e foi copiado")
	t._gui_input(_tecla(KEY_H, 0, true, true))
	conferir(t.referencia_visivel, "Ctrl+Shift+H mostra a referência de atalhos")
	antes = falso.enviados.size()
	t._gui_input(_tecla(KEY_ESCAPE))
	conferir(not t.referencia_visivel and falso.enviados.size() == antes, "Esc fecha a referência sem ir ao shell")
	var pediu := [false]
	t.pediu_purista.connect(func() -> void: pediu[0] = true)
	t._gui_input(_tecla(KEY_P, 0, true, true))
	conferir(pediu[0], "Ctrl+Shift+P pede o modo purista")
	t.free()
	falso.free() # sem _ready (fora da árvore), o cliente não virou filho do terminal
