extends Control
## Tela inicial: Continuar, Novo jogo, Carregar, Configurações e Sair. Novo jogo e Carregar
## escolhem um dos três espaços de jogo salvo (Saves); o jogo abre a estação com aquele progresso.
## Tudo funciona pelo teclado (setas e Enter) ou pelo mouse.

const PROMPT := "penguin@antarctica:~$ whoami"
const PISCAR_SEGUNDOS := 0.5
const COR := Color("#85c78a")
const COR_TEXTO := Color("#d5e9c2")
const COR_FUNDO_BOTAO := Color("#13241c")

## Onde ficam os jogos salvos e as preferências (os testes trocam).
var pasta_saves := Saves.PASTA
var arquivo_configuracoes := Configuracoes.ARQUIVO_PADRAO
var configuracoes: Configuracoes
## A tela de espaços está escolhendo onde começar um jogo novo (true) ou o que carregar (false).
var escolhendo_novo := false
var escolhendo_apagar := false
## O espaço que pediu confirmação para ser apagado por um jogo novo (0: nenhum).
var confirmar_espaco := 0

@onready var _linha: Label = %Linha
var _menu: VBoxContainer
var _versao: Label
var _tempo := 0.0
var _cursor_visivel := true


func _ready() -> void:
	Saves.migrar(Saves.ANTIGO, pasta_saves)
	if pasta_saves == Saves.PASTA:
		_ativar_descarte.call_deferred()
	configuracoes = Configuracoes.carregar(arquivo_configuracoes)
	configuracoes.aplicar()
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 4)
	_menu.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_menu.position = Vector2(220, 240)
	_menu.custom_minimum_size = Vector2(200, 0)
	add_child(_menu)
	_versao = Label.new()
	_versao.text = "v" + str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	_versao.add_theme_font_size_override("font_size", 8)
	_versao.add_theme_color_override("font_color", Color(COR_TEXTO, 0.5))
	_versao.position = Vector2(6, 346)
	add_child(_versao)
	if OS.has_feature("template"):
		var atualizacao := Atualizacao.new()
		add_child(atualizacao)
		atualizacao.versao_nova.connect(avisar_versao_nova)
		atualizacao.verificar(_versao.text)
	get_viewport().size_changed.connect(_centralizar)
	mostrar_principal()
	_atualizar_linha()


## Mostra ao lado da versão que saiu uma nova e como atualizar.
func avisar_versao_nova(tag: String) -> void:
	_versao.text = Configuracoes.localizar("v%s   ·   saiu a versão %s: rode \"Atualizar Terminal Heroes\"") % [
		ProjectSettings.get_setting("application/config/version", "0.0.0"), tag]
	_versao.add_theme_color_override("font_color", COR)


func _process(delta: float) -> void:
	_tempo += delta
	if _tempo >= PISCAR_SEGUNDOS:
		_tempo = 0.0
		_cursor_visivel = not _cursor_visivel
		_atualizar_linha()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel") and not _e_principal():
		mostrar_principal()
		get_viewport().set_input_as_handled()


## Os textos dos botões da tela atual, na ordem (usado nos testes).
func opcoes() -> PackedStringArray:
	var textos := PackedStringArray()
	for filho in _menu.get_children():
		if filho is Button:
			textos.append((filho as Button).text)
	return textos


func mostrar_principal() -> void:
	confirmar_espaco = 0
	escolhendo_apagar = false
	_limpar()
	var tem_jogo := Saves.algum(pasta_saves)
	if tem_jogo:
		_botao(Configuracoes.localizar("Continuar"), continuar)
	_botao(Configuracoes.localizar("Novo jogo"), func() -> void: mostrar_espacos(true))
	if tem_jogo:
		_botao(Configuracoes.localizar("Carregar jogo"), func() -> void: mostrar_espacos(false))
	_botao(Configuracoes.localizar("Configurações"), mostrar_configuracoes)
	_botao("English" if configuracoes.idioma == "pt" else "Português", _alternar_idioma)
	_botao(Configuracoes.localizar("Sair"), func() -> void: get_tree().quit())
	_focar()


func _alternar_idioma() -> void:
	configuracoes.idioma = CatalogoIdiomas.proximo(configuracoes.idioma)
	configuracoes.salvar()
	configuracoes.aplicar()
	mostrar_principal()


func mostrar_espacos(novo: bool, apagar := false) -> void:
	escolhendo_novo = novo
	escolhendo_apagar = apagar
	_limpar()
	if apagar:
		_rotulo(Configuracoes.localizar("Qual jogo apagar?"))
	else:
		_rotulo(Configuracoes.localizar("Onde começar o jogo novo?") if novo
			else Configuracoes.localizar("Qual jogo carregar?"))
	for espaco in range(1, Saves.QUANTOS + 1):
		var texto := Saves.texto(espaco, pasta_saves)
		if novo and confirmar_espaco == espaco:
			texto = Configuracoes.localizar("Apagar o espaço %d e começar de novo? Enter confirma") % espaco
		elif apagar and confirmar_espaco == espaco:
			texto = Configuracoes.localizar("Apagar o espaço %d e seu laboratório? Enter confirma") % espaco
		var botao := _botao(texto, escolher_espaco.bind(espaco))
		botao.disabled = not novo and not Saves.existe(espaco, pasta_saves)
	if not novo and not apagar:
		_botao(Configuracoes.localizar("Apagar jogo"), func() -> void:
			confirmar_espaco = 0
			mostrar_espacos(false, true))
	_botao(Configuracoes.localizar("Voltar"), mostrar_principal)
	_focar()


func escolher_espaco(espaco: int) -> void:
	if not escolhendo_novo and not escolhendo_apagar:
		jogar(espaco)
		return
	if Saves.existe(espaco, pasta_saves) and confirmar_espaco != espaco:
		confirmar_espaco = espaco # primeiro aperto avisa; o segundo apaga
		mostrar_espacos(escolhendo_novo, escolhendo_apagar)
		_focar_espaco.bind(espaco).call_deferred()
		return
	if escolhendo_apagar:
		if Saves.apagar(espaco, pasta_saves):
			_tentar_descarte()
			mostrar_principal()
		else:
			_rotulo(Configuracoes.localizar("Não foi possível apagar o jogo."))
		return
	mostrar_perfis(espaco)


func mostrar_perfis(espaco: int) -> void:
	_limpar()
	_rotulo(Configuracoes.localizar("Perfil de assistência"))
	var descricoes := [
		"Filhote · orientação automática",
		"Explorador · dicas progressivas sob demanda",
		"Veterano · uma pista sob demanda",
	]
	for i in Configuracoes.PERFIS.size():
		_botao(Configuracoes.localizar(descricoes[i]), mostrar_inicio.bind(espaco, Configuracoes.PERFIS[i]))
	_botao(Configuracoes.localizar("Voltar"), mostrar_espacos.bind(true))
	_focar()


func mostrar_inicio(espaco: int, perfil: String) -> void:
	_limpar()
	_rotulo(Configuracoes.localizar("O rádio precisa identificar você.\nQuer treinar no CRT antes de se apresentar?"))
	_botao(Configuracoes.localizar("Começar The First Boot"), comecar_novo.bind(espaco, perfil, true))
	_botao(Configuracoes.localizar("Ir direto para Who Am I?"), comecar_novo.bind(espaco, perfil, false))
	_botao(Configuracoes.localizar("Voltar"), mostrar_perfis.bind(espaco))
	_focar()


func comecar_novo(espaco: int, perfil: String, tutorial: bool) -> void:
	if Saves.novo(espaco, pasta_saves, tutorial).is_empty():
		_rotulo(Configuracoes.localizar("Não foi possível gravar o novo jogo."))
		return
	configuracoes.perfil = perfil
	configuracoes.aplicar()
	_tentar_descarte()
	jogar(espaco)


func _ativar_descarte() -> void:
	var raiz := get_tree().root
	if not raiz.has_node("DescarteCampanhas"):
		var descarte := DescarteCampanhas.new()
		descarte.name = "DescarteCampanhas"
		raiz.add_child(descarte)


func _tentar_descarte() -> void:
	var descarte := get_tree().root.get_node_or_null("DescarteCampanhas") as DescarteCampanhas
	if pasta_saves == Saves.PASTA and descarte != null:
		descarte.solicitar_tentativa()


func _focar_espaco(espaco: int) -> void:
	if confirmar_espaco == espaco and (escolhendo_novo or escolhendo_apagar):
		var botao := _menu.get_child(espaco) as Button
		if botao != null and botao.is_inside_tree():
			botao.grab_focus()


func continuar() -> void:
	var espaco := configuracoes.ultimo_espaco
	if espaco == 0 or not Saves.existe(espaco, pasta_saves):
		espaco = 0
		for i in range(1, Saves.QUANTOS + 1):
			if Saves.existe(i, pasta_saves):
				espaco = i
				break
	if espaco > 0:
		jogar(espaco)


func mostrar_configuracoes() -> void:
	_limpar()
	_rotulo(Configuracoes.localizar("Configurações"))
	_botao(Configuracoes.localizar("Tela cheia: %s") %
		(Configuracoes.localizar("sim") if configuracoes.tela_cheia else Configuracoes.localizar("não")), func() -> void:
		configuracoes.tela_cheia = not configuracoes.tela_cheia
		_guardar_configuracoes(0))
	_botao(Configuracoes.localizar("Letra do terminal: %d   (← diminui, → aumenta)") % configuracoes.tamanho_fonte, func() -> void:
		_mudar_fonte(2)).gui_input.connect(_setas_da_fonte)
	_botao(Configuracoes.localizar("Idioma: %s") %
		CatalogoIdiomas.idiomas().get(configuracoes.idioma, "Português"), func() -> void:
		configuracoes.idioma = CatalogoIdiomas.proximo(configuracoes.idioma)
		_guardar_configuracoes(2))
	_botao(Configuracoes.localizar("Terminal e atalhos"), mostrar_opcoes_terminal)
	_botao(Configuracoes.localizar("Sinais sonoros da estação: %s") %
		(Configuracoes.localizar("ligados") if configuracoes.som_estacao else Configuracoes.localizar("desligados")),
		func() -> void:
			configuracoes.som_estacao = not configuracoes.som_estacao
			_guardar_configuracoes(4))
	_botao(Configuracoes.localizar("Perfil de assistência: %s") % Configuracoes.localizar(configuracoes.perfil), func() -> void:
		var indice := Configuracoes.PERFIS.find(configuracoes.perfil)
		configuracoes.perfil = Configuracoes.PERFIS[(indice + 1) % Configuracoes.PERFIS.size()]
		_guardar_configuracoes(5))
	_botao(Configuracoes.localizar("Diagnóstico do ambiente"), mostrar_diagnostico)
	_botao(Configuracoes.localizar("Voltar"), mostrar_principal)
	_focar()


func mostrar_diagnostico(resultado: Dictionary = {}) -> void:
	var dados := resultado if not resultado.is_empty() else DiagnosticoAmbiente.executar()
	_limpar()
	_rotulo(Configuracoes.localizar("Diagnóstico do ambiente"))
	_rotulo(str(dados.get("resumo", "")))
	for linha: String in dados.get("detalhes", []):
		_rotulo(linha)
	var acao := str(dados.get("acao", ""))
	if not acao.is_empty():
		_rotulo(acao)
	_botao(Configuracoes.localizar("Verificar novamente"), mostrar_diagnostico)
	_botao(Configuracoes.localizar("Voltar"), mostrar_configuracoes)
	_focar()


func mostrar_opcoes_terminal() -> void:
	_limpar()
	_rotulo(Configuracoes.localizar("Terminal e atalhos"))
	_opcoes_do_terminal()
	_botao(Configuracoes.localizar("Voltar"), mostrar_configuracoes)
	_focar()


## Aparência e atalhos do terminal: cada botão alterna entre as opções (Enter ou clique).
func _opcoes_do_terminal() -> void:
	var c := configuracoes
	var proximo := func(lista: Array, atual) -> Variant: return lista[(lista.find(atual) + 1) % lista.size()]
	var cursor := Configuracoes.localizar(c.estilo_cursor)
	_botao(Configuracoes.localizar("Cursor do terminal: %s") % cursor, func() -> void:
		c.estilo_cursor = proximo.call(TerminalVivo.ESTILOS_CURSOR, c.estilo_cursor)
		_guardar_configuracoes(0, true))
	_botao(Configuracoes.localizar("Cursor pisca: %s") %
		(Configuracoes.localizar("sim") if c.cursor_pisca else Configuracoes.localizar("não")), func() -> void:
		c.cursor_pisca = not c.cursor_pisca
		_guardar_configuracoes(1, true))
	_botao(Configuracoes.localizar("Contraste alto: %s") %
		(Configuracoes.localizar("sim") if c.alto_contraste else Configuracoes.localizar("não")), func() -> void:
		c.alto_contraste = not c.alto_contraste
		_guardar_configuracoes(2, true))
	_botao(Configuracoes.localizar("Modo purista (só o terminal, Ctrl+Shift+P): %s") %
		(Configuracoes.localizar("sim") if c.purista else Configuracoes.localizar("não")), func() -> void:
		c.purista = not c.purista
		_guardar_configuracoes(3, true))
	_botao(Configuracoes.localizar("Ctrl+C copia o texto selecionado: %s") %
		(Configuracoes.localizar("sim") if c.ctrl_c_copia else Configuracoes.localizar("não, sempre interrompe")), func() -> void:
		c.ctrl_c_copia = not c.ctrl_c_copia
		_guardar_configuracoes(4, true))
	_botao(Configuracoes.localizar("Histórico do terminal: %d linhas") % c.historico, func() -> void:
		c.historico = proximo.call(Configuracoes.HISTORICOS, c.historico)
		_guardar_configuracoes(5, true))
	_botao(Configuracoes.localizar("Teclas F da estação: %s") % Controles.rotulo_funcoes(),
		func() -> void:
			c.atalhos_com_modificador = not c.atalhos_com_modificador
			_guardar_configuracoes(6, true))


## Abre a estação com o progresso do espaço.
func jogar(espaco: int) -> void:
	configuracoes.ultimo_espaco = espaco
	configuracoes.salvar()
	var estacao: Estacao = load("res://cenas/estacao.tscn").instantiate()
	estacao.arquivo_progresso = Saves.caminho(espaco, pasta_saves)
	estacao.arquivo_configuracoes = arquivo_configuracoes
	var arvore := get_tree()
	arvore.root.add_child(estacao)
	arvore.current_scene = estacao
	estacao.teatro = Teatro.new()
	estacao.teatro.instalar(estacao)
	queue_free()


func _mudar_fonte(passo: int) -> void:
	configuracoes.tamanho_fonte = clampi(configuracoes.tamanho_fonte + passo, AtalhosTerminal.FONTE_MINIMA, AtalhosTerminal.FONTE_MAXIMA)
	_guardar_configuracoes(1)


func _setas_da_fonte(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_left"):
		_mudar_fonte(-1)
		get_viewport().set_input_as_handled()
	elif evento.is_action_pressed("ui_right"):
		_mudar_fonte(1)
		get_viewport().set_input_as_handled()


func _guardar_configuracoes(foco: int, terminal := false) -> void:
	configuracoes.salvar()
	configuracoes.aplicar()
	if terminal:
		mostrar_opcoes_terminal()
	else:
		mostrar_configuracoes()
	_menu.get_child(foco + 1).grab_focus()


func _e_principal() -> bool:
	return opcoes().has(Configuracoes.localizar("Sair"))


func _limpar() -> void:
	for filho in _menu.get_children():
		_menu.remove_child(filho)
		filho.queue_free()
	_centralizar()


func _botao(texto: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.add_theme_font_size_override("font_size", 10)
	botao.add_theme_color_override("font_color", COR_TEXTO)
	botao.add_theme_color_override("font_focus_color", COR)
	botao.add_theme_color_override("font_hover_color", COR)
	var normal := StyleBoxFlat.new()
	normal.bg_color = COR_FUNDO_BOTAO
	normal.set_content_margin_all(3)
	var foco := normal.duplicate() as StyleBoxFlat
	foco.border_color = COR
	foco.set_border_width_all(1)
	botao.add_theme_stylebox_override("normal", normal)
	botao.add_theme_stylebox_override("hover", foco)
	botao.add_theme_stylebox_override("focus", foco)
	botao.add_theme_stylebox_override("pressed", foco)
	botao.add_theme_stylebox_override("disabled", normal)
	botao.pressed.connect(acao)
	_menu.add_child(botao)
	return botao


func _rotulo(texto: String) -> void:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.add_theme_font_size_override("font_size", 10)
	rotulo.add_theme_color_override("font_color", COR)
	_menu.add_child(rotulo)


func _focar() -> void:
	for filho in _menu.get_children():
		if filho is Button and not (filho as Button).disabled:
			if filho.is_inside_tree():
				(filho as Button).grab_focus()
			return


func _centralizar() -> void:
	var tela := get_viewport().get_visible_rect().size
	var largura := 300.0
	_menu.custom_minimum_size = Vector2(largura, 0)
	_menu.position = Vector2(roundf((tela.x - largura) / 2.0), 168)
	_versao.position = Vector2(6, tela.y - 14)


func _atualizar_linha() -> void:
	_linha.text = PROMPT + (" █" if _cursor_visivel else "  ")
