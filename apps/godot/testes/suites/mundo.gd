extends "res://testes/suites/base.gd"


func executar(raiz: Window) -> int:
	_testar_pinguins()
	_testar_tiles()
	_testar_mosaico()
	_testar_gerador()
	_testar_roteador()
	_testar_aviso(raiz)
	_testar_estado_objetivos()
	_testar_penguin_brain()
	_testar_diagnostico_tempestade()
	_testar_diagnosticos_primeiro_voo()
	_testar_handbook()
	_testar_assistencia()
	_testar_orientacoes()
	_testar_progresso()
	_testar_eventos()
	_testar_observador_radio()
	_testar_ronda_logs()
	_testar_pulso_gerador()
	_testar_catalogo_mobiliario()
	return falhas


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
	conferir(Pinguim.mais_proximo(Vector2(15, 0), pontos, 30.0) == 1, "interativo mais próximo")
	conferir(Pinguim.mais_proximo(Vector2(60, 0), pontos, 30.0) == -1, "nada ao alcance")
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
	conferir(solta.size() == 8 and Vector2(-12, -12) not in solta and solta[0] == Vector2(-12, -9),
		"peça solta recua e chanfra as quatro quinas")
	var corredor := GerenciadorTiles.poligono(GerenciadorTiles.O | GerenciadorTiles.L)
	conferir(corredor[0] == Vector2(-16, -12) and corredor[2] == Vector2(16, 12), "ligada dos lados encosta nos vizinhos")
	var costa := Mapa.new(3, 3, GeradorMapa.MAR)
	costa.definir(Vector2i(1, 1), GeradorMapa.NEVE, false)
	conferir(not TerrenoEstacao.vertice_mar(costa, Vector2i(3, 3)) and TerrenoEstacao.vertice_mar(costa, Vector2i(2, 2)),
		"litoral respeita o centro da terra e arredonda no vértice com três vizinhos de mar")
	var t := GerenciadorTiles.carregar()
	conferir(t == GerenciadorTiles.carregar(), "gerenciador em cache")
	for id in ["mina", "taberna", "lago", "campina", "margem"]:
		conferir(t.fonte(id) >= 0, "atlas do PixelLab: " + id)
	for pedra in [false, true]:
		var sala := InteriorPolar.planta(pedra)
		conferir(sala.andavel(Vector2i(10, 5)) and sala.andavel(Vector2i(11, 11)), "CRT e escada livres")
		conferir(sala.e_alto(Vector2i(0, 5)) and sala.e_alto(Vector2i(10, 12)), "limites sólidos")
	for nome in t.nomes:
		var dados: Dictionary = t.dados["tilesets"][nome]
		conferir(dados["blob"].size() == 47, "%s: as 47 máscaras do blob" % nome)
		conferir(dados["cheio"].size() > 1 and dados["vazio"].size() > 1, "%s: variações giradas do cheio e do vazio" % nome)
		conferir(t.solido(nome, false) == (nome == "margem"), "%s: semântica do terreno baixo" % nome)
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
		conferir(alcance.has(m.aurora), "semente %d: Aurora alcançável" % semente)
		for identidade in ["pc-edicao", "pc-revisao"]:
			var pcs := m.objetos_da("terminal").filter(func(pc: Dictionary) -> bool: return pc["interacao"] == identidade)
			conferir(pcs.size() == 1 and alcance.has(pcs[0]["celula"] + Vector2i.DOWN),
				"semente %d: %s único e alcançável" % [semente, identidade])
		var radios := m.objetos_da("radio")
		conferir(radios.size() == 1 and radios[0]["interacao"] == "radio" and
			alcance.has(radios[0]["celula"] + Vector2i.DOWN), "semente %d: rádio único e alcançável" % semente)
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


func _testar_mosaico() -> void:
	for tela in [Vector2(640, 208), Vector2(960, 540), Vector2(420, 300)]:
		var zonas := MosaicoTerminal.dividir(tela, true, true)
		var area := Rect2(Vector2.ZERO, tela)
		conferir(area.encloses(zonas.grade) and area.encloses(zonas.painel) and area.encloses(zonas.rodape),
			"as três áreas ficam inteiras na janela %s" % tela)
		conferir(not zonas.grade.intersects(zonas.painel) and not zonas.grade.intersects(zonas.rodape) and not zonas.painel.intersects(zonas.rodape),
			"grade, instruções e atalhos não se sobrepõem")
	var estreito := MosaicoTerminal.dividir(Vector2(420, 300), true, true)
	conferir(estreito.grade.end.y < estreito.painel.position.y, "janela estreita empilha os painéis")


func _testar_roteador() -> void:
	Controles.registrar()
	var C := RoteadorEntrada.Contexto
	var r := RoteadorEntrada.new()
	var mudancas: Array = []
	r.mudou.connect(func(a: int, b: int) -> void: mudancas.append([a, b]))
	conferir(r.atual == C.EXPLORACAO and r.movimento_livre() and r.nome() == "Exploration", "começa explorando")
	conferir(r.acao(_tecla(KEY_E)) == "interagir" and r.acao(_tecla(KEY_ESCAPE)) == "pausar", "E interage, Esc pausa")
	conferir(r.acao(_tecla(KEY_F1)) == "dica" and r.acao(_tecla(KEY_F10)) == "", "F1 consulta dicas na exploração")
	conferir(r.ir(C.DIALOGO) and not r.movimento_livre(), "diálogo segura o pinguim")
	conferir(r.acao(_tecla(KEY_E)) == "dialogo_avancar" and r.acao(_tecla(KEY_ESCAPE)) == "fechar", "E avança a leitura, Esc fecha")
	conferir(r.acao(_tecla(KEY_PAGEDOWN)) == "dialogo_abaixo", "PgDn rola o diálogo")
	conferir(r.acao(_tecla(KEY_F12)) == "pausar", "F12 pausa no diálogo")
	conferir(not r.ir(C.TERMINAL_ACOPLADO), "do diálogo não se vai direto ao terminal")
	conferir(r.ir(C.EXPLORACAO) and r.ir(C.TERMINAL_ACOPLADO) and r.no_terminal(), "exploração abre o terminal")
	for tecla in [KEY_E, KEY_ESCAPE, KEY_SPACE, KEY_W, KEY_C]:
		conferir(r.acao(_tecla(tecla)) == "", "no terminal, a tecla %s vai para o shell" % OS.get_keycode_string(tecla))
	conferir(r.acao(_tecla(KEY_F11)) == "terminal_alternar" and r.acao(_tecla(KEY_F10)) == "terminal_sair", "F11 e F10 no terminal")
	conferir(r.acao(_tecla(KEY_F12)) == "pausar", "F12 pausa no terminal")
	conferir(r.acao(_tecla(KEY_F1)) == "dica", "F1 pede uma dica no terminal")
	_testar_perfil_de_funcoes(r)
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


func _testar_perfil_de_funcoes(roteador: RoteadorEntrada) -> void:
	var f10 := _tecla(KEY_F10)
	f10.ctrl_pressed = true
	conferir(roteador.acao(f10).is_empty(), "Ctrl+F10 chega à aplicação no perfil padrão")
	f10.shift_pressed = true
	Controles.funcoes_com_modificador = true
	conferir(roteador.acao(f10) == "terminal_sair", "o perfil com modificador religa Ctrl+Shift+F10 à estação")
	conferir(roteador.acao(_tecla(KEY_F10)).is_empty(), "F10 é enviado ao aplicativo quando o atalho foi remapeado")
	var altgr := _tecla(KEY_Q)
	altgr.ctrl_pressed = true
	altgr.alt_pressed = true
	altgr.unicode = "/".unicode_at(0)
	conferir(roteador.acao(altgr).is_empty() and ProtocoloLabd.teclar(1, altgr).get("texto") == "/",
		"AltGr no ABNT2 continua produzindo o caractere")
	Controles.funcoes_com_modificador = false


func _testar_aviso(raiz: Window) -> void:
	var aviso := Aviso.new()
	raiz.add_child(aviso)
	aviso.avisar("✓ um")
	aviso.avisar("✓ dois")
	conferir(aviso.visible and aviso.text == "✓ um" and aviso.ocupado(), "aviso: mostra o primeiro e guarda o segundo")
	aviso._process(Aviso.DURACAO + 0.01)
	conferir(aviso.text == "✓ dois", "aviso: depois do tempo, o próximo da fila")
	aviso._process(Aviso.DURACAO + 0.01)
	conferir(not aviso.visible and not aviso.ocupado(), "aviso: fila vazia, some")
	aviso.free()


func _testar_penguin_brain() -> void:
	var brain := PenguinBrain.new()
	var pc := TerminalVivo.new()
	pc.missao = Campanha.VIGIA
	pc.identidade = "pc-mina"
	pc.sessao = 51
	var b := brain.registrar(pc)
	var dados := {"objetivos": ["a", "b"], "validavel": true}
	brain.abrir(b, dados)
	conferir(brain.consultar("Sol") and not brain.consultar("Aurora"), "consulta restrita ao parceiro")
	conferir(brain.apoio("Bruma") == b.estudo and brain.apoio("visitante") == null, "parceiros compartilham o estudo")
	var mudancas := []
	brain.mudou.connect(func(_m: String, v: Array, _s: Dictionary) -> void: mudancas.append(v))
	var leitura := {"missao": pc.missao, "sessao": 51, "objetivos": [true, false],
		"observados": [true, true], "sondas": {"aceso": false}, "completa": false}
	for erro in [{"sessao": 50}, {"missao": Campanha.RADIO}, {"observados": [false]}]:
		conferir(not brain.receber(b, leitura.merged(erro, true)), "rejeita leitura indevida")
	brain.receber(b, leitura)
	brain.receber(b, leitura)
	leitura.sondas.aceso = true
	brain.receber(b, leitura)
	leitura.observados[0] = false
	brain.receber(b, leitura)
	conferir(mudancas == [[true, false], [true, false], [null, false]], "distingue sonda, repetição e incerteza")
	mudancas.back()[1] = true
	conferir(brain.objetivos(pc.missao) == [null, false], "ouvintes não alteram a leitura")
	b.estudo.objetivos.atualizar([true, true], [])
	conferir(brain.dica("Bruma") == Roteiro.fala("brain.aguardar"), "não garante sucesso com leitura inconclusiva")
	brain.atualizar(12.1)
	conferir(brain.objetivos(pc.missao).is_empty(), "vigia sem confirmação expira")
	brain.invalidar()
	conferir(not brain.receber(b, leitura) and not brain.consultar("Sol"), "descarta retorno após desconexão")
	pc.sessao = 52
	brain.abrir(b, dados)
	leitura.sessao = 52
	conferir(brain.receber(b, leitura), "aceita nova sessão")
	var outro := TerminalVivo.new()
	outro.missao = pc.missao
	outro.identidade = "outro"
	outro.sessao = 53
	var outro_pc := brain.registrar(outro)
	brain.abrir(outro_pc, dados)
	brain.encerrar(outro_pc)
	conferir(b.estudo == outro_pc.estudo and not brain.objetivos(pc.missao).is_empty(), "fechar um PC preserva a leitura do par")
	outro.free()
	brain.encerrar(b)
	conferir(not brain.receber(b, leitura) and brain.objetivos(pc.missao).is_empty(), "bancada encerrada")
	pc.free()


func _testar_estado_objetivos() -> void:
	var estado := EstadoObjetivos.new()
	conferir(estado.atualizar([false, true], [true, false]).is_empty() and not estado.cumprido(1),
		"a primeira observação só estabelece o estado e ignora valores inconclusivos")
	conferir(estado.atualizar([true, true], [true, true]) == [0], "só a passagem de pendente a cumprido gera reação")
	conferir(estado.atualizar([false, false], [false, true]).is_empty(), "uma perda confirmada não gera aviso de conclusão")
	conferir(estado.cumprido(0) and not estado.cumprido(1), "uma leitura inconclusiva preserva o objetivo cumprido")
	conferir(estado.atualizar([true, true], []) == [1], "a recuperação confirmada gera uma nova reação")
	estado.limpar()
	conferir(not estado.cumprido(0) and estado.atualizar([true, true], []).is_empty(),
		"o reinício descarta as leituras anteriores e a primeira validação volta a ser silenciosa")


func _testar_diagnostico_tempestade() -> void:
	var estudo := ContextoPedagogico.new(DiagnosticoTempestade.MISSAO)
	estudo.receber({"objetivos": ["Mapas", "Diário", "Caminho", "Originais"]})
	var estado := {"objetivos": [false, false, false, false], "observados": [true, true, true, false],
		"sondas": {"backup-mapas": true, "backup-farol": false, "backup-diario": true, "backup-diario-legivel": false,
			"caminho-relativo": true, "original-diario": false}}
	estudo.observar_validacao(estado)
	conferir(estudo.diagnosticos.get(0, "").contains("farol.txt") and estudo.diagnosticos.get(1, "").contains("permissões"),
		"sondas identificam subpasta ausente e falta de leitura")
	conferir(estudo.diagnosticos.get(2, "").contains("relativo") and not estudo.diagnosticos.has(3),
		"caminho relativo recebe feedback, observação inconclusiva não gera diagnóstico")
	var idioma := Configuracoes.idioma_ativo
	Configuracoes.idioma_ativo = "en"
	estado["sondas"] = {"backup-diario": true, "backup-diario-legivel": true, "caminho": false}
	estudo.observar_validacao(estado)
	conferir(estudo.diagnosticos.get(1, "").contains("newest entry") and estudo.diagnosticos.get(2, "").contains("is missing"),
		"diário divergente e caminho ausente recebem diagnóstico em inglês")
	estado.erase("sondas")
	estudo.observar_validacao(estado)
	conferir(estudo.diagnosticos.is_empty(), "sem sondas conclusivas o diagnóstico anterior some")
	Configuracoes.idioma_ativo = idioma


func _testar_diagnosticos_primeiro_voo() -> void:
	var manual := ContextoPedagogico.new(DiagnosticoPedagogico.MANUAL)
	manual.receber({"objetivos": ["Código", "Contagem", "Ordenação"]})
	var sondas := {"codigo-presente": false, "linhas-presente": true, "linhas-legivel": false,
		"ordenados-presente": true, "ordenados-legivel": true, "ordenados-iguais": true}
	manual.observar_validacao({"objetivos": [false, false, false], "sondas": sondas})
	conferir(manual.diagnosticos[0].contains("codigo.txt") and manual.diagnosticos[1].contains("permissões") and
		manual.diagnosticos[2].contains("mesma ordem"), "o Manual distingue ausência, leitura e ordem")
	sondas["linhas-legivel"] = true
	sondas["linhas-com-numero"] = false
	manual.observar_validacao({"objetivos": [false, false, true], "observados": [false, true, true], "sondas": sondas})
	conferir(manual.diagnosticos.size() == 1 and manual.diagnosticos[1].contains("contagem numérica"),
		"resultado corrigido e leitura inconclusiva somem do diagnóstico")

	var casa := ContextoPedagogico.new(DiagnosticoPedagogico.ORGANIZACAO)
	casa.receber({"objetivos": ["Pastas", "Fotos", "Notas", "Temporários"]})
	casa.observar_validacao({"objetivos": [false, false, false, false],
		"sondas": {"pasta-fotos": true, "pasta-notas": false, "fotos-origem": true, "temporarios-restantes": true}})
	conferir(casa.diagnosticos[0].contains("pastas") and casa.diagnosticos[1].contains(".png") and
		casa.diagnosticos[2].contains("~/organizado/notas") and casa.diagnosticos[3].contains(".tmp"),
		"o Depósito explica as quatro entregas em paralelo")


func _testar_handbook() -> void:
	const CAMINHO := "user://teste-handbook-campanha.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CAMINHO))
	var p := Progresso.carregar(CAMINHO)
	var manual := ContextoPedagogico.new(DiagnosticoPedagogico.MANUAL)
	manual.receber({"objetivos": ["Código", "Contagem", "Ordenação"]})
	manual.aprender({"objetivos": [false, true, true], "observados": [true, true, false]}, p)
	var salvo := Progresso.carregar(CAMINHO)
	conferir("entrada-arquivo" in salvo.conceitos_descobertos and "ordenacao" not in salvo.conceitos_descobertos,
		"a contagem desbloqueia leitura de entrada, sem desbloquear uma observação inconclusiva")
	conferir(salvo.solicitar_reinicio(manual.missao) and salvo.confirmar_reinicio(manual.missao), "reconcilia o reset da missão")
	conferir("contagem" in Progresso.carregar(CAMINHO).conceitos_descobertos, "um reset preserva o conceito aprendido")
	var legado := FileAccess.open(CAMINHO, FileAccess.WRITE)
	legado.store_string('{"versao":1,"etapas_tutorial":[0],"completas":["permission-gate"]}')
	legado.close()
	salvo = Progresso.carregar(CAMINHO)
	conferir("saida" in salvo.conceitos_descobertos and "entrada-arquivo" in salvo.conceitos_descobertos and
		"permissoes" in salvo.conceitos_descobertos, "save legado recupera fichas do prólogo e de conquistas")
	for missao: String in Campanha.MISSOES + [Campanha.VIGIA, Campanha.LINUX, Campanha.SINAIS, Campanha.REVISAO]:
		conferir(not ColecaoHandbook.trilha(missao).is_empty(), "%s concede conceitos" % missao)
	conferir("segundo-plano" in ColecaoHandbook.trilha(Campanha.VIGIA)[1], "Vigília desbloqueia segundo plano no Handbook")
	conferir("arvore" in ColecaoHandbook.trilha(Campanha.LINUX)[1], "Atlas desbloqueia árvore no Handbook")
	conferir("duas-contas" in ColecaoHandbook.trilha(Campanha.REVISAO)[1], "Revisão desbloqueia trabalho entre contas no Handbook")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CAMINHO))


func _testar_orientacoes() -> void:
	var idioma := Configuracoes.idioma_ativo
	var perfil := Configuracoes.perfil_ativo
	for lingua in ["pt", "en"]:
		Configuracoes.idioma_ativo = lingua
		Configuracoes.perfil_ativo = "Explorador"
		for missao in Campanha.MISSOES:
			var estudo := ContextoPedagogico.new(missao)
			var quantidade := 3 if missao in [Campanha.IDENTIDADE, Campanha.MANUAL] else 4
			estudo.enunciados.resize(quantidade)
			var leitura := []
			leitura.resize(quantidade)
			leitura.fill(false)
			var catalogo: Dictionary = CatalogoIdiomas.buscar(lingua, "pedagogia", missao, {})
			for i in quantidade:
				var passo := estudo.orientacao_atual()
				conferir(not passo.is_empty() and passo == catalogo.get("passo_%d" % i), "orientação de %s em %s" % [missao, lingua])
				if i > 0:
					var pista := estudo.proxima_dica()
					Configuracoes.perfil_ativo = "Filhote"
					conferir(not pista.is_empty() and pista == catalogo.get("pista_%d" % i) and estudo.dica_automatica() == pista, "pista acompanha a etapa")
					Configuracoes.perfil_ativo = "Explorador"
				estudo.dica = "anterior"
				leitura[i] = true
				estudo.observar_validacao({"objetivos": leitura})
				conferir(estudo.dica.is_empty(), "limpa pista ao avançar")
			conferir(estudo.orientacao_atual().is_empty(), "fim das orientações")
		_testar_radio_e_porta()
		_testar_orientacoes_extras(lingua)
	Configuracoes.idioma_ativo = idioma
	Configuracoes.perfil_ativo = perfil


func _testar_orientacoes_extras(lingua: String) -> void:
	Configuracoes.perfil_ativo = "Explorador"
	for par in [[Campanha.VIGIA, 2], [Campanha.LINUX, 4], [Campanha.SINAIS, 4], [Campanha.REVISAO, 2]]:
		var estudo := ContextoPedagogico.new(par[0])
		estudo.enunciados.resize(par[1])
		var catalogo: Dictionary = CatalogoIdiomas.buscar(lingua, "pedagogia", par[0], {})
		conferir(estudo.orientacao_atual() == catalogo.get("passo_0"), "orientação inicial de %s em %s" % [par[0], lingua])
	var vigia := ContextoPedagogico.new(Campanha.VIGIA)
	vigia.enunciados = ["shell", "vigia"]
	vigia.observar_validacao({"objetivos": [false, false], "sondas": {"shell-presente": false, "aceso": false, "registro": false}})
	conferir(vigia.diagnosticos.get(0) == vigia.texto("shell_ausente"), "Vigília diagnostica shell.txt ausente")
	vigia.observar_validacao({"objetivos": [true, false], "sondas": {"shell-presente": true, "aceso": false, "registro": true}})
	conferir(vigia.diagnosticos.get(1) == vigia.texto("sem_processo"), "Vigília diagnostica arquivo fabricado sem processo ativo")
	var eq := EstadoEquipamento.new(&"teste")
	conferir(eq.desconhecido() and eq.cor() == EstadoEquipamento.CORES[EstadoEquipamento.Estado.DESCONHECIDO], "equipamento começa desconhecido com cor neutra")
	eq.definir(EstadoEquipamento.Estado.OPERACIONAL)
	conferir(eq.operacional() and eq.cor() == EstadoEquipamento.CORES[EstadoEquipamento.Estado.OPERACIONAL], "equipamento operacional tem cor verde")


func _testar_radio_e_porta() -> void:
	var radio := ContextoPedagogico.new(Campanha.RADIO)
	radio.observar_validacao({"objetivos": [true, true, true, false], "sondas": {"portadora": true}})
	conferir(radio.diagnosticos == {3: radio.texto("diagnostico_parcial")}, "reconhece frequência correta")
	radio.observar_validacao({"objetivos": [true, true, true, false], "sondas": {"portadora": false}})
	conferir(radio.diagnosticos == {3: radio.texto("diagnostico_frequencia")}, "orienta a recalibração")
	var porta := ContextoPedagogico.new(Campanha.PORTA)
	porta.enunciados = ["a", "b", "c", "d"]
	porta.observar_validacao({"objetivos": [false, true, true, false]})
	conferir(porta.diagnosticos.keys() == [3], "texto divergente não prova falta de permissão")
	porta.observar_validacao({"objetivos": [false, false, false, true], "observados": [true, true, false, true]})
	conferir(porta.diagnosticos.keys() == [0, 1], "escrita inconclusiva aguarda confirmação")
	Configuracoes.perfil_ativo = "Veterano"
	conferir(porta.orientacao_atual().is_empty(), "Veterano pede a pista quando quiser")
	porta.observar_validacao({"objetivos": [true, true, true, true]})
	conferir(porta.diagnosticos.is_empty(), "recuperação limpa diagnósticos")


func _testar_assistencia() -> void:
	var perfil := Configuracoes.perfil_ativo
	var estudo := ContextoPedagogico.new("silent-radio")
	estudo.receber({"objetivos": ["Rádio"], "dicas": ["leia o registro", "procure por ERRO"]})
	Configuracoes.perfil_ativo = "Filhote"
	conferir(estudo.dica_automatica().contains("leia") and estudo.proxima_dica().contains("procure"),
		"Filhote recebe a primeira pista e F1 aprofunda")
	Configuracoes.perfil_ativo = "Explorador"
	estudo.limpar()
	conferir(estudo.dica_automatica().is_empty() and estudo.proxima_dica().contains("leia") and
		estudo.proxima_dica().contains("procure"), "Explorador recebe dicas progressivas sob demanda")
	Configuracoes.perfil_ativo = "Veterano"
	conferir(estudo.dica_automatica().is_empty() and estudo.proxima_dica().contains("leia") and
		estudo.proxima_dica().contains("leia"), "Veterano recebe uma pista a pedido")
	Configuracoes.perfil_ativo = perfil


func _testar_progresso() -> void:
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
	conferir(lido.solicitar_reinicio("permission-gate"), "o pedido de reset fica gravado antes de chamar o labd")
	lido = Progresso.carregar(arquivo)
	conferir(lido.reinicios_pendentes == ["permission-gate"] and not lido.completa("permission-gate"),
		"um reset interrompido pode ser retomado e suspende a conquista anterior")
	conferir(lido.confirmar_reinicio("permission-gate"), "a confirmação consolida o reset")
	lido = Progresso.carregar(arquivo)
	conferir(lido.completas.is_empty() and lido.reinicios_pendentes.is_empty(), "a confirmação é durável")
	var corrompido := FileAccess.open(arquivo, FileAccess.WRITE)
	corrompido.store_string("{nada")
	corrompido.close()
	var bloqueado := Progresso.carregar(arquivo)
	conferir(bloqueado.completas.is_empty(), "arquivo corrompido não inventa conquistas")
	conferir(not bloqueado.salvar() and FileAccess.get_file_as_string(arquivo) == "{nada",
		"arquivo corrompido é preservado e não recebe identidade Linux nova")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(arquivo))


func _testar_eventos() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://teste-rodar-eventos.json"))
	var p := Progresso.carregar("user://teste-rodar-eventos.json")
	var mundo := EventosMissao.estado(p)
	conferir(not mundo.servidor_aberto and mundo.clima == Clima.LIMPO, "eventos: sem progresso, o mundo começa trancado e limpo")
	p.marcar("silent-radio", true)
	p.marcar("before-the-storm", true)
	conferir(EventosMissao.estado(p).clima == Clima.LIMPO, "eventos: o rádio limpa o clima pela ordem da campanha, mesmo se o save gravou outra")
	conferir(not EventosMissao.estado(p).servidor_aberto, "eventos: o servidor só abre com a Permission Gate")
	p.marcar(Campanha.PORTA, true)
	conferir(EventosMissao.estado(p).servidor_aberto, "eventos: Permission Gate abre o servidor")
	p.marcar("silent-radio", false)
	conferir(EventosMissao.estado(p).clima == Clima.TEMPESTADE, "eventos: reiniciar o rádio traz a tempestade de volta")

	var gatilho := EventosMissao.Gatilho
	var tipo := EventosMissao.TipoAcao
	var conclusao := EventosMissao.Evento.new("before-the-storm", gatilho.MISSAO_CONCLUIDA)
	var acoes := EventosMissao.acoes(conclusao)
	var momento := acoes.filter(func(acao: EventosMissao.Acao) -> bool: return not acao.de_estado())
	conferir(momento.size() == 2 and momento[0].tipo == tipo.AVISO and momento[1].tipo == tipo.FALA,
		"eventos: aviso e fala são reações; o clima é estado")
	var objetivo := EventosMissao.Evento.new("silent-radio", gatilho.OBJETIVO_CONCLUIDO, 0)
	conferir(EventosMissao.acoes(objetivo).size() == 1, "eventos: objetivo declarado tem reação própria")
	objetivo.objetivo = 2
	conferir(EventosMissao.acoes(objetivo).is_empty(), "eventos: objetivo sem regra não tem reação")
	objetivo.objetivo = -1
	conferir(EventosMissao.acoes(objetivo).is_empty(), "eventos: objetivo sem índice é recusado")
	conclusao.objetivo = 0
	conferir(EventosMissao.acoes(conclusao).is_empty(), "eventos: conclusão com índice é recusada")
	_testar_catalogo_de_acoes()


func _testar_catalogo_de_acoes() -> void:
	var tipo := EventosMissao.TipoAcao
	conferir(not EventosMissao.Acao.new(tipo.ABRIR_SERVIDOR, "outro alvo").valida(), "ações: portão tem alvo fixo")
	conferir(not EventosMissao.Acao.new(tipo.DEFINIR_CLIMA, "valor desconhecido").valida(), "ações: clima recebe valores conhecidos")
	conferir(not EventosMissao.Acao.new(tipo.AVISO, " ").valida(), "ações: aviso precisa de mensagem")
	for regra in EventosMissao._regras:
		conferir(regra.evento.valido() and regra.evento.missao in Campanha.MISSOES, "catálogo: regra da campanha válida")
		for acao in regra.acoes:
			conferir(acao.valida(), "catálogo: ação válida para %s" % regra.evento.missao)


class ClienteRadioFalso extends ClienteLabd:
	var pedidos: Array[Dictionary] = []

	func enviar(mensagem: Dictionary) -> void:
		pedidos.append(mensagem)

	func conectado() -> bool:
		return true


func _testar_observador_radio() -> void:
	const ESTADO := EstadoEquipamento.Estado
	var radio := ObservadorRadio.new()
	var terminal := TerminalVivo.new()
	var cliente := ClienteRadioFalso.new()
	terminal.cliente = cliente
	terminal.missao = ObservadorRadio.MISSAO
	terminal.sessao = 7
	var transicoes: Array[int] = []
	radio.equipamento.mudou.connect(func(_anterior: int, atual: int) -> void: transicoes.append(atual))
	radio.conectar(cliente, false)
	radio.acompanhar(terminal)
	radio._process(ObservadorRadio.INTERVALO)
	conferir(cliente.pedidos == [ProtocoloLabd.validar(terminal.missao, terminal.sessao)], "a consulta usa o PTY enquanto está ativo")
	for leitura in [[false, false], [false, false], [true, false], [true, true], [true, true]]:
		terminal._ao_receber(_leitura_radio(leitura[0], leitura[1]).merged({"sessao": 7}))
	terminal._ao_receber(_leitura_radio(false, false).merged({"sessao": 6}))
	conferir(transicoes == [ESTADO.INOPERANTE, ESTADO.DEGRADADO, ESTADO.EM_RECUPERACAO, ESTADO.OPERACIONAL],
		"leituras repetidas ou de outro PTY não mudam as transições confirmadas")
	radio.acompanhar(null)
	radio._process(ObservadorRadio.INTERVALO)
	conferir(cliente.pedidos.back() == ProtocoloLabd.validar(terminal.missao), "sem PTY, a consulta continua pelo cliente")
	cliente.mensagem_recebida.emit(_leitura_radio(false, false))
	conferir(radio.equipamento.estado == ESTADO.INOPERANTE, "a recaída chega sem PTY")
	cliente.mensagem_recebida.emit(_leitura_radio(false, false).merged({"sondas": {}}, true))
	conferir(radio.equipamento.estado == ESTADO.DESCONHECIDO, "sonda inconclusiva não equivale a falha confirmada")
	radio.preparando(true)
	cliente.mensagem_recebida.emit(_leitura_radio(true, true))
	conferir(radio.equipamento.estado == ESTADO.DESCONHECIDO, "reinício ignora resposta em trânsito")
	radio.preparando(false)
	cliente.mensagem_recebida.emit(_leitura_radio(true, true))
	conferir(radio.equipamento.estado == ESTADO.OPERACIONAL, "uma nova leitura volta a ser aceita")
	cliente.desconectado.emit("conexão perdida")
	conferir(radio.equipamento.estado == ESTADO.DESCONHECIDO, "perda de comunicação invalida a leitura")
	terminal.free()
	cliente.free()
	radio.free()


func _leitura_radio(portadora: bool, nominal: bool) -> Dictionary:
	return {"tipo": "validacao", "missao": ObservadorRadio.MISSAO, "sondas": {"portadora": portadora},
		"objetivos": [false, false, false, nominal], "observados": [true, true, true, true]}


func _testar_ronda_logs() -> void:
	var estudo := ContextoPedagogico.new(Campanha.RONDA)
	var texto := func(chave: String) -> String: return estudo.texto(chave)
	for idioma in ["pt", "en"]:
		Configuracoes.idioma_ativo = idioma
		Configuracoes.perfil_ativo = "Explorador"
		var ausentes := DiagnosticoPedagogico.explicar(Campanha.RONDA, {
			"objetivos": [false, false, false],
			"sondas": {"alertas-presente": false, "setores-presente": false, "script-presente": false},
		}, texto)
		conferir(ausentes.size() == 3 and str(ausentes[0]).contains("alertas.log") and str(ausentes[2]).contains("ronda.sh"),
			"ronda (%s): arquivos ausentes diagnosticados" % idioma)
		var sem_exec := DiagnosticoPedagogico.explicar(Campanha.RONDA, {
			"objetivos": [true, true, false],
			"sondas": {"alertas-presente": true, "setores-presente": true, "script-presente": true, "script-executavel": false},
		}, texto)
		conferir(str(sem_exec.get(2, "")).contains("chmod +x"), "ronda (%s): diagnostica script sem +x" % idioma)
		var divergente := DiagnosticoPedagogico.explicar(Campanha.RONDA, {
			"objetivos": [false, false, false],
			"sondas": {"alertas-presente": true, "setores-presente": true, "script-presente": true, "script-executavel": true},
		}, texto)
		conferir(divergente.size() == 3 and str(divergente[2]).contains("$1"),
			"ronda (%s): diagnostica script executável divergente" % idioma)
		var descobertas: Array[String] = []
		ColecaoHandbook.incluir_missao(descobertas, Campanha.RONDA)
		for id in ["unicos", "script-bash", "execucao"]:
			conferir(descobertas.has(id), "ronda (%s): handbook inclui %s" % [idioma, id])
		conferir(ColecaoHandbook.leitura(descobertas).contains("chmod +x"), "ronda (%s): ficha legível" % idioma)
	Configuracoes.idioma_ativo = "pt"


func _testar_pulso_gerador() -> void:
	var estudo := ContextoPedagogico.new(Campanha.PULSO)
	var texto := func(chave: String) -> String: return estudo.texto(chave)
	for idioma in ["pt", "en"]:
		Configuracoes.idioma_ativo = idioma
		var sobrescrito := DiagnosticoPedagogico.explicar(Campanha.PULSO, {
			"objetivos": [false, false, false],
			"sondas": {"cabecalho-preservado": false, "config-estavel": false, "servico-rodando": false},
		}, texto)
		conferir(str(sobrescrito.get(0, "")).contains(">>") and str(sobrescrito.get(2, "")).contains("pulso.sh"),
			"pulso (%s): diagnostica sobrescrita e serviço parado" % idioma)
		var sighup := DiagnosticoPedagogico.explicar(Campanha.PULSO, {
			"objetivos": [true, true, false],
			"sondas": {"servico-rodando": true, "pulso-ativo": false},
		}, texto)
		conferir(str(sighup.get(2, "")).contains("kill -HUP"), "pulso (%s): diagnostica necessidade de SIGHUP" % idioma)
		var descobertas: Array[String] = []
		ColecaoHandbook.incluir_missao(descobertas, Campanha.PULSO)
		for id in ["anexar", "stderr", "sinais"]:
			conferir(descobertas.has(id), "pulso (%s): handbook inclui %s" % [idioma, id])
	Configuracoes.idioma_ativo = "pt"


func _testar_catalogo_mobiliario() -> void:
	for id: String in CatalogoMobiliario.PECAS:
		var spec: Dictionary = CatalogoMobiliario.PECAS[id]
		conferir(ResourceLoader.exists(str(spec["textura"])), "mobiliário: textura existe para " + id)
		conferir(float(spec["escala"]) > 0.0 and spec["colisao"].x > 0.0 and spec["colisao"].y > 0.0,
			"mobiliário: escala e colisão válidas para " + id)
		var movel := CatalogoMobiliario.criar(id, Vector2(100, 120))
		conferir(movel != null and movel.position == Vector2(100, 120) and movel.sprite != null,
			"mobiliário: instancia peça " + id)
		if movel != null:
			movel.free()
	conferir(CatalogoMobiliario.criar("inexistente", Vector2.ZERO) == null, "mobiliário: peça desconhecida devolve null")
	for ambiente in ["taberna", "mina"]:
		var itens := CatalogoMobiliario.layout(ambiente)
		conferir(not itens.is_empty(), "mobiliário: layout declarado para " + ambiente)
		conferir(itens.any(func(i: Dictionary) -> bool: return i.get("destaque", false)),
			"mobiliário: destaque declarado para " + ambiente)
	conferir(CatalogoMobiliario.ENTRADAS_BASE.size() == 3, "mobiliário: entradas físicas da base declaradas")
