extends "res://testes/suites/base.gd"


func executar(_raiz: Window) -> int:
	_testar_atualizacao()
	_testar_saves()
	_testar_descarte()
	return falhas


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


func _testar_saves() -> void:
	var pasta := "user://teste-saves"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pasta.path_join(Saves.MIGRACAO)))
	for espaco in range(1, Saves.QUANTOS + 1):
		Saves.apagar(espaco, pasta)
	conferir(not Saves.algum(pasta) and Saves.texto(2, pasta) == "Espaço 2 — vazio", "saves: começa sem jogos")
	var antigo := "user://teste-saves-antigo.json"
	var legado := FileAccess.open(antigo, FileAccess.WRITE)
	legado.store_string('{"versao":1,"completas":["who-am-i"]}')
	legado.close()
	conferir(Saves.migrar(antigo, pasta) and Saves.resumo(1, pasta)["concluidas"] == 1, "saves: o progresso antigo vira o espaço 1")
	conferir(not Saves.migrar(antigo, pasta), "saves: migrar de novo não apaga o espaço 1")
	var caminho := Saves.novo(1, pasta)
	conferir(Saves.resumo(1, pasta)["concluidas"] == 0 and caminho == Saves.caminho(1, pasta), "saves: jogo novo zera o espaço")
	var p := Progresso.carregar(caminho)
	var identidade := p.campanha
	conferir(identidade.length() == 32, "save tem identidade de campanha")
	Saves.novo(2, pasta)
	var segundo := Progresso.carregar(Saves.caminho(2, pasta))
	conferir(segundo.campanha != identidade, "slots usam identidades diferentes")
	p.marcar("who-am-i", true)
	p.marcar("forgotten-manual", true)
	var r := Saves.resumo(1, pasta)
	conferir(r["concluidas"] == 2 and not str(r["atualizado"]).is_empty(), "saves: o resumo traz missões e quando salvou")
	conferir(Saves.texto(1, pasta).begins_with("Espaço 1 — 2 de %d missões" % Campanha.MISSOES.size()), "saves: texto do espaço")
	conferir(Progresso.carregar(caminho).campanha == identidade, "reabrir preserva a identidade Linux")
	p.campanha = "../invalido"
	conferir(not p.salvar() and Progresso.carregar(caminho).campanha == identidade,
		"falha de gravação não substitui o save válido")
	Saves.novo(1, pasta)
	conferir(Progresso.carregar(caminho).campanha != identidade, "sobrescrever slot cria outra campanha")
	conferir(Progresso.carregar(Saves.caminho(2, pasta)).campanha == segundo.campanha, "sobrescrever não afeta outro slot")
	Saves.apagar(2, pasta)
	Saves.apagar(1, pasta)
	conferir(not Saves.migrar(antigo, pasta), "apagar o slot 1 não restaura o save legado")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(antigo))
	var invalido := FileAccess.open(antigo, FileAccess.WRITE)
	invalido.store_string('{"versao":2,"campanha":"../save","completas":[]}')
	invalido.close()
	conferir(not Progresso.carregar(antigo).salvar(), "save v2 inválido não troca de Linux nem é sobrescrito")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(antigo))
	_testar_configuracoes(pasta, identidade)


func _testar_descarte() -> void:
	var pasta := "user://teste-descarte-%d" % OS.get_process_id()
	var caminho := Saves.novo(1, pasta)
	var primeira := Progresso.carregar(caminho)
	var identidade := primeira.campanha
	conferir(ClienteLabd.comando_descarte("Windows", "/labd", "Ubuntu", identidade) == PackedStringArray(
		["wsl.exe", "--distribution", "Ubuntu", "--cd", "~", "--exec", "/labd", "campanha", "remover", identidade]),
		"descarte usa os mesmos argumentos de WSL que a campanha")
	conferir(DescarteCampanhas.registrar(identidade, pasta), "registra intenção antes de trocar o save")
	conferir(not DescarteCampanhas.pode_descartar(identidade, pasta), "interrupção antes da troca preserva o save")
	var copia := Saves.caminho(2, pasta)
	conferir(DirAccess.copy_absolute(ProjectSettings.globalize_path(caminho),
		ProjectSettings.globalize_path(copia)) == OK, "copia identidade para outro slot")
	Saves.novo(1, pasta)
	conferir(not primeira.marcar("who-am-i", true) and not primeira.completa("who-am-i"),
		"janela antiga não sobrescreve o save novo nem marca conquista em memória")
	conferir(not DescarteCampanhas.pode_descartar(identidade, pasta), "a cópia em outro slot protege o Linux")
	conferir(Saves.apagar(2, pasta), "apaga a última referência")
	conferir(DescarteCampanhas.pendentes(pasta).has(identidade) and DescarteCampanhas.pode_descartar(identidade, pasta),
		"a fila em disco encontra a campanha removida")
	DescarteCampanhas.confirmar(identidade, pasta)
	conferir(not DescarteCampanhas.pendentes(pasta).has(identidade), "confirmação retira a pendência")
	var nova := Progresso.carregar(caminho).campanha
	Saves.apagar(1, pasta)
	DescarteCampanhas.confirmar(nova, pasta)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pasta.path_join(DescarteCampanhas.PASTA_FILA)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pasta))


func _testar_configuracoes(pasta: String, identidade: String) -> void:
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
	lida.atalhos_com_modificador = true
	lida.som_estacao = false
	lida.idioma = "en"
	lida.salvar()
	Configuracoes.guardar_purista(true, arquivo)
	var terminal_lido := Configuracoes.carregar(arquivo)
	conferir(terminal_lido.estilo_cursor == "barra" and terminal_lido.alto_contraste and terminal_lido.purista
		and not terminal_lido.ctrl_c_copia and terminal_lido.historico == 50000, "configurações do terminal: salvas e lidas")
	terminal_lido.aplicar()
	conferir(Controles.funcoes_com_modificador and not Configuracoes.sons_ativos and Configuracoes.idioma_ativo == "en",
		"perfil de atalhos, áudio e idioma são guardados")
	var radio_en := TraducoesMissao.aplicar("silent-radio", {
		"titulo": "The Silent Radio", "objetivos": ["", "", "", ""], "dicas": ["", "", "", ""]})
	conferir(radio_en["dicas"][0].contains("README-en") and GuiaRadio.conclusao().begins_with("The calibration"),
		"as dicas e a explicação do rádio respeitam o idioma")
	conferir(Saves.texto(2, pasta) == "Slot 2 — empty" and Campanha.apresentacao("who-am-i").begins_with("Welcome"),
		"jogos salvos e apresentação da campanha em inglês")
	conferir(TraducoesMissao.aplicar("forgotten-manual", {
		"titulo": "x", "objetivos": ["", "", ""], "dicas": ["", "", "", ""]})["objetivos"][0].begins_with("Find the hidden"),
		"objetivos legados traduzidos sem alterar a validação")
	var parcial := TraducoesMissao.aplicar("forgotten-manual", {
		"titulo": "Manual", "objetivos": ["Objetivo local"], "usuario": "penguin"})
	conferir(parcial["titulo"] == "The Forgotten Manual" and parcial["objetivos"] == ["Objetivo local"]
		and parcial["usuario"] == "penguin", "catálogo usa o texto original em listas incompatíveis")
	conferir(CatalogoIdiomas.proximo("pt") == "en" and CatalogoIdiomas.proximo("en") == "pt"
		and CatalogoIdiomas.texto("inexistente", "interface", "jeito", "Jeito") == "Jeito",
		"catálogo enumera idiomas e aceita fallback para idioma desconhecido")
	conferir(TerminalVivo.estilo_cursor == "barra" and TerminalVivo.purista and not AtalhosTerminal.ctrl_c_copia
		and ClienteLabd.historico == 50000, "configurações do terminal: aplicadas")
	conferir(ClienteLabd.comando("Linux", "/x/labd", "", 50000) == PackedStringArray(["/x/labd", "servir", "--historico", "50000"]),
		"histórico fora do padrão vai ao labd")
	conferir(ClienteLabd.comando("Linux", "/x/labd", "", 10000, identidade) ==
		PackedStringArray(["/x/labd", "servir", "--campanha", identidade]), "campanha é imutável por processo labd")
	Configuracoes.carregar("user://nao-existe.cfg").aplicar() # volta tudo ao padrão para os outros testes
	DirAccess.remove_absolute(ProjectSettings.globalize_path(arquivo))
	var r2 := RoteadorEntrada.new()
	r2.ir(RoteadorEntrada.Contexto.PAUSA)
	conferir(r2.acao(_tecla(KEY_M)) == "menu", "na pausa, M volta ao menu principal")
