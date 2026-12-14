class_name PainelPedagogico
extends Panel

var sala_linux := ""
var handbook_aberto := false
var _passo_exibido := ""
var _proxima_anunciada := ""

@onready var coluna: VBoxContainer = $Coluna
@onready var titulo: Label = $Coluna/Titulo
@onready var atual: Label = $Coluna/Leitura/Conteudo/Atual
@onready var leitura: ScrollContainer = $Coluna/Leitura
@onready var intro: Label = $Coluna/Leitura/Conteudo/Introducao
@onready var lista: Label = $Coluna/Leitura/Conteudo/Lista
@onready var conceitos: Label = $Coluna/Leitura/Conteudo/Conceitos
@onready var dica: Label = $Coluna/Leitura/Conteudo/Dica
@onready var passos: Button = $Coluna/Acoes/Passos
@onready var handbook: Button = $Coluna/Acoes/Handbook
@onready var proxima: Button = $Coluna/Acoes/Proxima


func _ready() -> void:
	$Coluna/Atalhos.text = CatalogoIdiomas.localizar("Ler painel: Ctrl+Shift+PgUp/PgDn")
	resized.connect(_encaixar_leitura)
	coluna.minimum_size_changed.connect(func() -> void: _encaixar_leitura.call_deferred())


func _encaixar_leitura() -> void:
	coluna.size = size - Vector2(12, 12)


func apresentar(estudo: ContextoPedagogico, contexto: Dictionary, progresso: Progresso, identidade: String,
		orientacao: String, proxima_missao: String) -> void:
	var completa := progresso.completa(estudo.missao)
	titulo.text = _titulo(estudo, contexto, identidade)
	_preencher_leitura(estudo, completa)
	dica.text = orientacao if estudo.dica.is_empty() else estudo.dica
	var tutorial := estudo.missao == PrimeirosPassos.MISSAO
	if not completa and dica.text.is_empty():
		dica.text = estudo.dica_automatica()
	if tutorial and not handbook_aberto:
		_orientar(estudo, progresso, completa)
	_contextualizar(estudo, progresso, identidade, completa)
	var passo := "%s/%d/%s" % [estudo.missao, estudo.primeiro_pendente(), completa]
	if not handbook_aberto and passo != _passo_exibido:
		_passo_exibido = passo
		leitura.set_deferred("scroll_vertical", 0)
	dica.visible = not handbook_aberto and not dica.text.is_empty()
	passos.visible = identidade == "crt" and not tutorial and not handbook_aberto
	passos.text = CatalogoIdiomas.localizar("Primeiros Passos")
	passos.tooltip_text = "Ctrl+Shift+B"
	handbook.visible = not identidade.is_empty()
	handbook.text = CatalogoIdiomas.localizar("Fechar Handbook" if handbook_aberto else "Handbook")
	handbook.tooltip_text = "Ctrl+Shift+J"
	proxima.visible = not proxima_missao.is_empty() and not handbook_aberto
	var rotulo_proxima := "Próxima atividade"
	if tutorial and not proxima_missao.is_empty():
		rotulo_proxima = "Voltar à campanha"
		if proxima_missao == Campanha.MISSOES[0]:
			rotulo_proxima = "Abrir Who Am I?" if completa else "Pular para Who Am I?"
	proxima.text = CatalogoIdiomas.localizar(rotulo_proxima) + " · Ctrl+Shift+N"
	if completa and not handbook_aberto and not proxima_missao.is_empty():
		var destino := TraducoesMissao.titulo(proxima_missao, str(Campanha.TITULOS.get(proxima_missao, "")))
		atual.text += "\n" + CatalogoIdiomas.localizar("A seguir no CRT: %s") % destino
		if proxima_missao != _proxima_anunciada:
			leitura.set_deferred("scroll_vertical", 0)
	_proxima_anunciada = proxima_missao


func _contextualizar(estudo: ContextoPedagogico, progresso: Progresso, identidade: String, completa: bool) -> void:
	if handbook_aberto:
		titulo.text = "Penguin Handbook"
		intro.text = ColecaoHandbook.leitura(progresso.conceitos_descobertos)
		atual.text = ""
		lista.text = ""
		conceitos.text = ""
	if estudo.missao == Campanha.SINAIS and not completa and not handbook_aberto:
		var chave := "rota.guia_sul" if identidade == "pc-sul" else "rota.guia"
		intro.text = Roteiro.fala(chave) + "\n" + intro.text
	if not progresso.historia.is_empty():
		var revisao := progresso.completa(Campanha.REVISAO)
		if handbook_aberto:
			intro.text = Roteiro.diario(progresso.historia, revisao) + "\n\n" + intro.text
		elif estudo.missao not in [PrimeirosPassos.MISSAO, Campanha.VIGIA]:
			intro.text += "\n\n" + Roteiro.boletim(progresso.historia, identidade, revisao)


func _orientar(estudo: ContextoPedagogico, progresso: Progresso, completa: bool) -> void:
	var etapa := estudo.primeiro_pendente()
	if not completa and etapa >= 0 and etapa < 5 and estudo.mostra_orientacao():
		atual.text += "\n" + Roteiro.fala("kernel.passo%d" % etapa)
	if not progresso.historia.has("kernel.lume") and (etapa >= 3 or completa or progresso.historia.has("kernel.disco")):
		var chave := "kernel.rotulo" if estudo.sondas.get("disquete") == false else "kernel.arquivo"
		atual.text += "\n" + Roteiro.fala(chave)


func _titulo(estudo: ContextoPedagogico, contexto: Dictionary, identidade: String) -> String:
	var missao := estudo.missao
	var texto := str(contexto.get("titulo", ""))
	var papel := str(contexto.get("papel", ""))
	if missao == Campanha.SINAIS:
		papel = identidade
	if missao == Campanha.REVISAO and not identidade.is_empty():
		papel = CatalogoIdiomas.localizar(papel, "estacao", "bancada." + identidade)
	if texto.is_empty():
		texto = TraducoesMissao.titulo(missao, str(Campanha.TITULOS.get(missao, estudo.texto("titulo"))))
	if papel.is_empty() or missao in [Campanha.LINUX, Campanha.VIGIA]:
		return texto
	var usuario := str(contexto.get("usuario", ""))
	return texto + "\n" + papel if usuario.is_empty() else texto + "\n%s · %s" % [papel, usuario]


func _preencher_leitura(estudo: ContextoPedagogico, completa: bool) -> void:
	if estudo.missao == Campanha.LINUX:
		atual.add_theme_constant_override("line_spacing", 0)
	else:
		atual.remove_theme_constant_override("line_spacing")
	var objetivos := estudo.enunciados
	var linhas := PackedStringArray()
	var pendente := estudo.primeiro_pendente()
	var detalhes := estudo.missao != PrimeirosPassos.MISSAO and not completa and not estudo.diagnosticos.is_empty()
	var posicao := 2 if detalhes else 3
	if lista.get_index() != posicao:
		lista.get_parent().move_child(lista, posicao)
	for i in objetivos.size():
		linhas.append(("✓ " if estudo.objetivos.cumprido(i) else "• ") + str(objetivos[i]))
		if detalhes and i != pendente and estudo.diagnosticos.has(i):
			linhas.append("  ↳ " + str(estudo.diagnosticos[i]))
	if completa:
		linhas.append(Campanha.resultado(estudo.missao))
	lista.text = "\n".join(linhas)
	atual.text = _passo_atual(estudo, completa)
	var secoes := PackedStringArray([estudo.introducao(), estudo.texto("entrada")])
	if estudo.missao == Campanha.LINUX and not sala_linux.is_empty():
		secoes.append(sala_linux + " · " + Roteiro.fala("atlas." + sala_linux))
	intro.text = "\n\n".join(secoes)
	conceitos.text = "\n\n".join([estudo.texto("conceitos"), estudo.texto("programas"), estudo.feedback]).strip_edges()


func _passo_atual(estudo: ContextoPedagogico, completa: bool) -> String:
	if not estudo.validavel:
		return CatalogoIdiomas.localizar("Prática livre")
	if completa:
		if estudo.missao == Campanha.VIGIA:
			return CatalogoIdiomas.localizar("Missão concluída") + "\n" + estudo.texto("conclusao")
		return CatalogoIdiomas.localizar("Missão concluída")
	var total := estudo.enunciados.size()
	if total == 0:
		return estudo.texto("entrada")
	var tarefa := estudo.objetivo_atual()
	var texto := CatalogoIdiomas.localizar("Objetivos verificados") if tarefa.is_empty() else CatalogoIdiomas.localizar("Agora: %s") % tarefa
	var etapa := estudo.primeiro_pendente()
	var orientacao := estudo.orientacao_atual()
	if not orientacao.is_empty():
		texto += "\n" + orientacao
	if estudo.diagnosticos.has(etapa):
		texto += "\n" + str(estudo.diagnosticos[etapa])
	return "%d/%d · %s" % [total - estudo.restantes(), total, texto]


func rolar(direcao: int) -> void:
	if visible:
		leitura.scroll_vertical += direcao * maxi(24, int(leitura.size.y) - 12)


func focar_dica() -> void:
	var mensagem := dica.text
	await get_tree().process_frame
	await get_tree().process_frame
	if dica.is_visible_in_tree() and dica.text == mensagem:
		var fim := dica.position.y + dica.size.y
		leitura.scroll_vertical = 0 if fim <= leitura.size.y else roundi(dica.position.y)


func alternar_handbook(estudo: ContextoPedagogico) -> void:
	handbook_aberto = not handbook_aberto
	if handbook_aberto:
		estudo.rolagem = leitura.scroll_vertical
	leitura.set_deferred("scroll_vertical", 0 if handbook_aberto else estudo.rolagem)


static func topo_acoplado(tela: Vector2, fracao: float) -> float:
	var topo := roundf(tela.y * (1.0 - fracao))
	return minf(topo, roundf(tela.y * 0.21)) if tela.x < MosaicoTerminal.LARGURA_LADO_A_LADO else topo


func posicionar_terminal(tela: Vector2, topo: float, moldura: Panel, atalhos: Label, terminal: TerminalVivo, painel_aberto: bool) -> void:
	moldura.position = Vector2(0, topo)
	moldura.size = Vector2(tela.x, tela.y - topo)
	var mosaico := MosaicoTerminal.dividir(moldura.size, painel_aberto and moldura.visible, atalhos.visible)
	var rodape: Rect2 = mosaico.rodape
	atalhos.position = rodape.position
	atalhos.size = rodape.size
	if painel_aberto:
		var painel: Rect2 = mosaico.painel if moldura.visible else Rect2(tela.x - 195, 6, 189, minf(184, tela.y - 12))
		position = painel.position + (moldura.position if moldura.visible else Vector2.ZERO)
		size = painel.size
	if terminal != null:
		var grade: Rect2 = mosaico.grade
		terminal.position = grade.position
		terminal.size = grade.size
