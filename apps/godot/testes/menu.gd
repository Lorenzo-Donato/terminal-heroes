extends SceneTree
## Teste da tela inicial: godot --headless --path apps/godot --script res://testes/menu.gd
## Novo jogo, confirmação antes de apagar um espaço, carregar, configurações e entrar na estação.

const PASTA := "user://teste-menu-saves"
const CONFIG := "user://teste-menu-configuracoes.cfg"

var _falhas := 0
var _menu: Control
var _quadros := 0


func _initialize() -> void:
	for espaco in range(1, Saves.QUANTOS + 1):
		Saves.apagar(espaco, PASTA)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG))
	_menu = _abrir_menu()


func conferir(certo: bool, mensagem: String) -> void:
	if not certo:
		_falhas += 1
		printerr("FALHOU: ", mensagem)


func _abrir_menu() -> Control:
	var menu: Control = load("res://cenas/principal.tscn").instantiate()
	menu.pasta_saves = PASTA
	menu.arquivo_configuracoes = CONFIG
	root.add_child(menu)
	current_scene = menu
	return menu


func _process(_delta: float) -> bool:
	_quadros += 1
	if _quadros == 2:
		conferir(_menu.opcoes() == PackedStringArray(["Novo jogo", "Configurações", "English", "Sair"]), "sem jogo salvo: novo, configurações e sair (%s)" % ", ".join(_menu.opcoes()))
		_menu._alternar_idioma()
		conferir(Configuracoes.carregar(CONFIG).idioma == "en", "idioma da tela inicial persiste")
		conferir(_menu.opcoes() == PackedStringArray(["New game", "Settings", "Português", "Quit"]), "menu principal em inglês")
		_menu.mostrar_configuracoes()
		conferir(_menu.opcoes()[0].begins_with("Full screen:"), "configurações em inglês")
		_menu.mostrar_espacos(true)
		conferir(_menu.opcoes()[0].begins_with("Slot 1 — empty"), "espaços em inglês")
		_menu.configuracoes.idioma = "pt"
		_menu.configuracoes.aplicar()
		_menu.mostrar_configuracoes()
		conferir(_menu.opcoes()[1].begins_with("Letra do terminal: 12"), "configurações mostram a letra")
		_menu.call("_mudar_fonte", 2)
		conferir(Configuracoes.carregar(CONFIG).tamanho_fonte == 14, "mudar a letra fica salvo")
		_menu.mostrar_principal()
		_menu.mostrar_espacos(true)
		conferir(_menu.opcoes().size() == Saves.QUANTOS + 1, "três espaços e voltar")
		_menu.escolher_espaco(2)
		conferir(_menu.opcoes().size() == 4 and not Saves.existe(2, PASTA), "novo jogo deixa escolher entre três perfis")
		_menu.mostrar_inicio(2, "Veterano")
		conferir(_menu.opcoes().has("Ir direto para Who Am I?"), "novos jogadores podem pular antes de abrir o laboratório")
		_menu.comecar_novo(2, "Veterano", true)
	elif _quadros == 4:
		conferir(current_scene is Estacao, "novo jogo abre a estação")
		var estacao := current_scene as Estacao
		conferir(estacao.arquivo_progresso == Saves.caminho(2, PASTA), "com o progresso do espaço escolhido")
		conferir(estacao.missao_atual() == PrimeirosPassos.MISSAO and Configuracoes.carregar(CONFIG).perfil == "Veterano",
			"salva o perfil e a escolha de começar o prólogo")
		estacao.progresso.marcar("who-am-i", true)
		estacao.progresso.ativar_tutorial(false)
		estacao.queue_free()
		_menu = _abrir_menu()
	elif _quadros == 6:
		conferir(_menu.opcoes() == PackedStringArray(["Continuar", "Novo jogo", "Carregar jogo", "Configurações", "English", "Sair"]), "com jogo salvo: continuar e carregar aparecem")
		_menu.mostrar_configuracoes()
		var acao_perfil := _menu._menu.get_child(6) as Button
		conferir(acao_perfil.text.begins_with("Perfil de assistência:"), "o perfil escolhido aparece nas configurações")
		acao_perfil.pressed.emit()
		conferir(Configuracoes.carregar(CONFIG).perfil == "Filhote", "alterar o perfil nas configurações persiste")
		_menu.mostrar_diagnostico(DiagnosticoAmbiente.interpretar(0, "labd 0.3.0\n  podman: /usr/bin/podman\nBackend de contêiner disponível.\n", "Linux"))
		conferir(_menu.opcoes() == PackedStringArray(["Verificar novamente", "Voltar"]), "tela de diagnóstico oferece reverificar e voltar")
		_menu.mostrar_espacos(true)
		_menu.escolher_espaco(2)
		conferir(current_scene == _menu and _menu.opcoes()[1].begins_with("Apagar o espaço 2"), "espaço ocupado pede confirmação antes de apagar")
		_menu.mostrar_espacos(false)
		conferir(_menu.opcoes()[1].begins_with("Espaço 2 — 1 de"), "carregar mostra o progresso do espaço")
		_menu.continuar()
	elif _quadros == 8:
		conferir(current_scene is Estacao and (current_scene as Estacao).progresso.completa("who-am-i"), "continuar abre o último espaço jogado")
		current_scene.queue_free()
		_menu = _abrir_menu()
	elif _quadros == 10:
		var identidade := Progresso.carregar(Saves.caminho(2, PASTA)).campanha
		_menu.mostrar_espacos(false, true)
		_menu.escolher_espaco(2)
		conferir(Saves.existe(2, PASTA), "apagar aguarda confirmação")
		_menu.escolher_espaco(2)
		conferir(not Saves.existe(2, PASTA) and DescarteCampanhas.pendentes(PASTA).has(identidade),
			"confirmação apaga o save e agenda o descarte")
		for espaco in range(1, Saves.QUANTOS + 1):
			Saves.apagar(espaco, PASTA)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG))
		_finalizar()
	return false


func _finalizar() -> void:
	await create_timer(0.3).timeout
	print("menu: ", "todas as verificações passaram" if _falhas == 0 else "%d falha(s)" % _falhas)
	quit(0 if _falhas == 0 else 1)
