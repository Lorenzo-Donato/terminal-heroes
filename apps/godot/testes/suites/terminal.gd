extends "res://testes/suites/base.gd"


func executar(raiz: Window) -> int:
	_testar_cliente()
	_testar_revisoes_da_validacao()
	_testar_teclas()
	_testar_mensagens()
	_testar_grade()
	_testar_render_terminal()
	_testar_rolagem()
	_testar_selecao()
	_testar_modo_selecao()
	_testar_busca()
	_testar_conexao_compartilhada()
	_testar_identidade()
	_testar_validacao_apos_reinicio()
	_testar_terminal_vivo(raiz)
	return falhas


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
	conferir(ClienteLabd.comando_diagnostico("Linux", "/x/labd") == PackedStringArray(["/x/labd", "--diagnostico"]),
		"diagnóstico no Linux roda direto")
	conferir(ClienteLabd.comando_diagnostico("Windows", ClienteLabd.LABD_NO_WSL, "Debian")
		== PackedStringArray(["wsl.exe", "--distribution", "Debian", "--cd", "~", "--exec", ClienteLabd.LABD_NO_WSL, "--diagnostico"]),
		"diagnóstico no Windows usa WSL sem shell")
	_testar_diagnostico_ambiente()


func _testar_revisoes_da_validacao() -> void:
	var cliente := ClienteLabd.new()
	var recebidas: Array[int] = []
	cliente.mensagem_recebida.connect(func(m: Dictionary) -> void: recebidas.append(int(m.get("revisao", 0))))
	var base := {"tipo": "validacao", "missao": "two-penguin-review", "sessao": 7}
	cliente._entregar(ProtocoloLabd.codificar(base))
	cliente._entregar(ProtocoloLabd.codificar(base.merged({"revisao": 2})))
	for atrasada in [{"revisao": 2}, {"sessao": 8, "revisao": 1}, {"revisao": 2.5},
		{"revisao": "3"}, {"revisao": 0x100000000}, {}]:
		cliente._entregar(ProtocoloLabd.codificar(base.merged(atrasada, true)))
	cliente._entregar(ProtocoloLabd.codificar(base.merged({"revisao": 3})))
	conferir(recebidas == [0, 2, 3], "validação antiga, duplicada ou inválida não é reaplicada entre bancadas")
	cliente.encerrar()
	cliente._entregar(ProtocoloLabd.codificar(base.merged({"revisao": 1})))
	conferir(recebidas == [0, 2, 3, 1], "outra conexão começa com uma nova sequência de validações")
	cliente.free()


func _testar_diagnostico_ambiente() -> void:
	for idioma in ["pt", "en"]:
		Configuracoes.idioma_ativo = idioma
		var ok := DiagnosticoAmbiente.interpretar(0, "labd 0.3.0\n  podman: /usr/bin/podman\nBackend de contêiner disponível.\n", "Linux")
		conferir(ok["pronto"] == true and str(ok["acao"]).is_empty(), "diagnóstico pronto (%s)" % idioma)
		var sem_podman := DiagnosticoAmbiente.interpretar(0, "labd 0.3.0\n  podman: não encontrado\n", "Windows", "Ubuntu")
		conferir(sem_podman["pronto"] == false and str(sem_podman["acao"]).contains("Podman")
			and PackedStringArray(sem_podman["detalhes"])[0].contains("Ubuntu"), "diagnóstico sem podman no WSL (%s)" % idioma)
		var sem_labd := DiagnosticoAmbiente.interpretar(127, "", "Windows", "")
		conferir(sem_labd["pronto"] == false and not str(sem_labd["acao"]).is_empty(), "diagnóstico sem labd (%s)" % idioma)
	Configuracoes.idioma_ativo = "pt"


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
	var base := {"tipo": "grade", "colunas": 20, "linhas": 3, "cursor": {"linha": 0, "coluna": 0, "visivel": true},
		"conteudo": [[{"c": 0, "t": "a"}], [{"c": 0, "t": "b"}], [{"c": 0, "t": "c"}]]}
	var delta := {"tipo": "grade", "colunas": 20, "linhas": 3, "cursor": {"linha": 2, "coluna": 4, "visivel": true},
		"alteradas": [{"i": 2, "t": [{"c": 0, "t": "novo"}]}]}
	var aplicada := GradeTerminal.aplicar(base, delta)
	conferir(aplicada["conteudo"].size() == 3 and GradeTerminal.texto_da_linha(aplicada["conteudo"][0]) == "a"
		and GradeTerminal.texto_da_linha(aplicada["conteudo"][2]) == "novo" and not aplicada.has("alteradas"),
		"grade incremental atualiza só as linhas alteradas")
	var so_cursor := GradeTerminal.aplicar(aplicada, {"tipo": "grade", "colunas": 20, "linhas": 3,
		"cursor": {"linha": 1, "coluna": 1, "visivel": true}, "alteradas": []})
	conferir(GradeTerminal.texto_da_linha(so_cursor["conteudo"][2]) == "novo" and so_cursor["cursor"]["linha"] == 1,
		"grade incremental vazia preserva conteúdo e atualiza cursor")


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
	altgr.ctrl_pressed = false
	for simbolo in ["/", "?", "|", "\\"]:
		altgr.unicode = simbolo.unicode_at(0)
		conferir(ProtocoloLabd.teclar(1, altgr).get("texto") == simbolo, "AltGr ABNT2: " + simbolo)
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


## O terminal de verdade, sem labd: o que cada tecla vira no protocolo.
func _testar_terminal_vivo(raiz: Window) -> void:
	var t := TerminalVivo.new()
	var falso := ClienteFalso.new()
	t.cliente = falso
	t.conectar_ao_abrir = false
	t.size = Vector2(300, 120)
	raiz.add_child(t)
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
	conferir(t.busca.visible and t._origem_grade().y >= t.busca.get_rect().end.y and
			falso.enviados.slice(antes).all(func(p: Dictionary) -> bool: return p["tipo"] == "redimensionar"),
		"Ctrl+Shift+F reserva espaço para a busca sem mandar teclas ao shell")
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


## Cliente que guarda o que o terminal mandaria ao labd.
class ClienteFalso extends ClienteLabd:
	var enviados: Array = []
	var iniciadas := 0

	func iniciar(_caminho: String = "") -> bool:
		iniciadas += 1
		return true

	func enviar(mensagem: Dictionary) -> void:
		enviados.append(mensagem)

	func conectado() -> bool:
		return true


func _testar_conexao_compartilhada() -> void:
	var cliente := ClienteFalso.new()
	for missao in ["who-am-i", "forgotten-manual"]:
		var t := TerminalVivo.new()
		t.missao = missao
		t.cliente = cliente
		var antes := cliente.enviados.size()
		t.conectar()
		t.conectar()
		conferir(cliente.enviados.size() == antes + 1 and cliente.enviados.back().get("missao") == missao,
			"um pedido por terminal enquanto a sessão abre")
		t._ao_receber({"tipo": "sessao_aberta", "sessao": antes + 1})
		t.liberar_sessao()
		conferir(cliente.enviados.back() == ProtocoloLabd.simples("fechar", antes + 1),
			"trocar de missão encerra apenas o PTY anterior")
		t.free()
	conferir(cliente.iniciadas == 0, "sessões de missões diferentes reaproveitam o daemon")
	cliente.free()


func _grade_falsa(total: int, deslocamento: int) -> Dictionary:
	return {"tipo": "grade", "sessao": 1, "colunas": 20, "linhas": 4,
		"rolagem": {"total": total, "deslocamento": deslocamento, "visivel": 4},
		"cursor": {"linha": 3, "coluna": 2, "visivel": true},
		"conteudo": [[{"c": 0, "t": "a"}], [{"c": 0, "t": "b"}], [{"c": 0, "t": "c"}], [{"c": 0, "t": "$"}]]}


func _testar_validacao_apos_reinicio() -> void:
	var t := TerminalVivo.new()
	var cliente := ClienteFalso.new()
	t.cliente = cliente
	t.sessao = 5
	var recebidas: Array[Dictionary] = []
	t.validacao.connect(func(resposta: Dictionary) -> void: recebidas.append(resposta))
	var antiga := {"tipo": "validacao", "missao": t.missao, "sessao": 5, "completa": true}
	t.reiniciar_missao()
	t._ao_receber(antiga)
	t._ao_receber({"tipo": "sessao_encerrada", "sessao": 5})
	t._ao_receber(antiga)
	t._ao_receber({"tipo": "validacao", "missao": t.missao, "completa": false})
	conferir(recebidas.size() == 1 and recebidas[0].get("completa") == false,
		"após o reinício, só a consulta sem sessão antiga tem resposta")
	t.free()
	cliente.free()


func _testar_identidade() -> void:
	var editor := TerminalVivo.new()
	var revisor := TerminalVivo.new()
	editor.identidade = "pc-edicao"
	revisor.identidade = "pc-revisao"
	for t in [editor, revisor]:
		t._ao_receber({"tipo": "sessao_aberta", "sessao": 1})
		conferir(t.sessao == 0, "um PC nomeado espera sua identidade na resposta de abertura")
		t._ao_receber({"tipo": "sessao_aberta", "terminal": "pc-revisao", "sessao": 2})
		t._ao_receber({"tipo": "sessao_aberta", "terminal": "pc-edicao", "sessao": 3})
	conferir(editor.sessao == 3 and revisor.sessao == 2, "cada PC recebe apenas sua sessão")
	editor.free()
	revisor.free()


func _testar_render_terminal() -> void:
	var r := RenderTerminal.new()
	conferir(r.celula.x > 0 and r.celula.y > 0, "RenderTerminal mede célula inicial")
	var antes := r.celula
	r.medir(AtalhosTerminal.FONTE_MAXIMA)
	conferir(r.celula.y >= antes.y and r.tamanho_fonte == AtalhosTerminal.FONTE_MAXIMA,
		"RenderTerminal recalcula métricas ao mudar fonte")
	conferir(RenderTerminal.so_ascii("penguin@antarctica:~$ ls -la"), "detecta texto ASCII")
	conferir(not RenderTerminal.so_ascii("ação 🐧"), "detecta texto não-ASCII")
	conferir(RenderTerminal.texto_aviso({}, "erro", false, false) == "labd: erro", "aviso de erro priorizado")
	conferir(RenderTerminal.texto_aviso({}, "", true, false).contains("SELEÇÃO") or RenderTerminal.texto_aviso({}, "", true, false).contains("SELECT"),
		"aviso do modo de seleção")
	var rolada := {"rolagem": {"total": 40, "deslocamento": 10, "visivel": 20}}
	conferir(not RenderTerminal.texto_aviso(rolada, "", false, false).is_empty(), "aviso de histórico fora do fim")
	conferir(RenderTerminal.texto_aviso({}, "", false, false).is_empty(), "sem aviso em operação normal")
