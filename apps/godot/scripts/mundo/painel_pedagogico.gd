class_name PainelPedagogico
extends PanelContainer

var handbook_aberto := false

@onready var titulo: Label = $Coluna/Titulo
@onready var atual: Label = $Coluna/Atual
@onready var leitura: ScrollContainer = $Coluna/Leitura
@onready var intro: Label = $Coluna/Leitura/Conteudo/Introducao
@onready var lista: Label = $Coluna/Leitura/Conteudo/Lista
@onready var conceitos: Label = $Coluna/Leitura/Conteudo/Conceitos
@onready var dica: Label = $Coluna/Dica
@onready var passos: Button = $Coluna/Passos
@onready var handbook: Button = $Coluna/Handbook
@onready var proxima: Button = $Coluna/Proxima


func _ready() -> void:
	$Coluna/Atalhos.text = Configuracoes.localizar("Ler painel: Ctrl+Shift+PgUp/PgDn")


func apresentar(estudo: ContextoPedagogico, contexto: Dictionary, progresso: Progresso, identidade: String,
		orientacao: String, proxima_missao: String) -> void:
	var completa := progresso.completa(estudo.missao)
	titulo.text = _titulo(estudo, contexto, identidade)
	_preencher_leitura(estudo, completa)
	dica.text = orientacao if estudo.dica.is_empty() else estudo.dica
	var tutorial := estudo.missao == PrimeirosPassos.MISSAO
	if tutorial and not completa and dica.text.is_empty() and Configuracoes.perfil_ativo == "Filhote":
		dica.text = PrimeirosPassos.dica(estudo.primeiro_pendente(), 0)
	if handbook_aberto:
		titulo.text = "Penguin Handbook"
		intro.text = PrimeirosPassos.handbook(progresso.etapas_tutorial)
		atual.text = ""
		lista.text = ""
		conceitos.text = ""
	dica.visible = not handbook_aberto and not dica.text.is_empty()
	passos.visible = identidade == "crt" and not tutorial and not handbook_aberto
	passos.text = Configuracoes.localizar("Primeiros Passos (Ctrl+Shift+B)")
	handbook.visible = not identidade.is_empty()
	handbook.text = Configuracoes.localizar("Fechar Handbook (Ctrl+Shift+J)" if handbook_aberto else "Penguin Handbook (Ctrl+Shift+J)")
	proxima.visible = not proxima_missao.is_empty() and not handbook_aberto
	var rotulo_proxima := "Próxima atividade (Ctrl+Shift+N)"
	if tutorial:
		rotulo_proxima = "Voltar à campanha (Ctrl+Shift+N)"
		if proxima_missao == Campanha.MISSOES[0]:
			rotulo_proxima = "Abrir Who Am I? (Ctrl+Shift+N)" if completa else "Pular para Who Am I? (Ctrl+Shift+N)"
	proxima.text = Configuracoes.localizar(rotulo_proxima)


func _titulo(estudo: ContextoPedagogico, contexto: Dictionary, identidade: String) -> String:
	var missao := estudo.missao
	var texto := str(contexto.get("titulo", ""))
	var papel := str(contexto.get("papel", ""))
	if missao == Campanha.REVISAO and not identidade.is_empty():
		papel = Configuracoes.localizar(papel, "estacao", "bancada." + identidade)
	if texto.is_empty():
		texto = TraducoesMissao.titulo(missao, str(Campanha.TITULOS.get(missao, estudo.texto("titulo"))))
	if papel.is_empty():
		return texto
	var usuario := str(contexto.get("usuario", ""))
	return texto + "\n" + papel if usuario.is_empty() else texto + "\n%s · %s" % [papel, usuario]


func _preencher_leitura(estudo: ContextoPedagogico, completa: bool) -> void:
	var objetivos := estudo.enunciados
	var linhas := PackedStringArray()
	var detalhes := estudo.missao == DiagnosticoTempestade.MISSAO and not completa and not estudo.diagnosticos.is_empty()
	var posicao := 0 if detalhes else 1
	if lista.get_index() != posicao:
		lista.get_parent().move_child(lista, posicao)
	for i in objetivos.size():
		linhas.append(("✓ " if estudo.objetivos.cumprido(i) else "• ") + str(objetivos[i]))
		if detalhes and estudo.diagnosticos.has(i):
			linhas.append("  ↳ " + str(estudo.diagnosticos[i]))
	if completa:
		linhas.append(Campanha.resultado(estudo.missao))
	lista.text = "\n".join(linhas)
	atual.text = _passo_atual(estudo, completa)
	var secoes := PackedStringArray([estudo.introducao(), estudo.texto("entrada")])
	intro.text = "\n\n".join(secoes)
	conceitos.text = "\n\n".join([estudo.texto("conceitos"), estudo.texto("programas"), estudo.feedback]).strip_edges()


func _passo_atual(estudo: ContextoPedagogico, completa: bool) -> String:
	if not estudo.validavel:
		return Configuracoes.localizar("Prática livre")
	if completa:
		return Configuracoes.localizar("Missão concluída")
	var total := estudo.enunciados.size()
	if total == 0:
		return estudo.texto("entrada")
	var tarefa := estudo.objetivo_atual()
	var texto := Configuracoes.localizar("Objetivos verificados") if tarefa.is_empty() else Configuracoes.localizar("Agora: %s") % tarefa
	var etapa := estudo.primeiro_pendente()
	if estudo.diagnosticos.has(etapa):
		texto += "\n" + str(estudo.diagnosticos[etapa])
	return "%d/%d · %s" % [total - estudo.restantes(), total, texto]


func rolar(direcao: int) -> void:
	if visible:
		leitura.scroll_vertical += direcao * maxi(24, int(leitura.size.y) - 12)


func alternar_handbook(estudo: ContextoPedagogico) -> void:
	handbook_aberto = not handbook_aberto
	if handbook_aberto:
		estudo.rolagem = leitura.scroll_vertical
	leitura.set_deferred("scroll_vertical", 0 if handbook_aberto else estudo.rolagem)


## O painel divide a largura com o terminal, exceto quando aberto sobre o modo purista.
func posicionar_terminal(tela: Vector2, topo: float, moldura: Panel, atalhos: Label, terminal: TerminalVivo) -> void:
	moldura.position = Vector2(0, topo)
	moldura.size = Vector2(tela.x, tela.y - topo)
	atalhos.position = Vector2(0, moldura.size.y - 11)
	atalhos.size = Vector2(tela.x - 4, 10)
	var purista := TerminalVivo.purista
	var coluna := custom_minimum_size.x + 6.0 if not titulo.text.is_empty() and moldura.visible and not purista else 0.0
	var topo_painel := topo + 4.0 if moldura.visible and not purista else 6.0
	_posicionar(tela, topo_painel, moldura.visible)
	if terminal != null:
		terminal.position = Vector2(2, 2)
		terminal.size = moldura.size - Vector2(4 + coluna, 4.0 if purista else 14.0)


func _posicionar(tela: Vector2, topo: float, aberto: bool) -> void:
	var altura := tela.y - topo - 5.0
	if not aberto:
		altura = minf(altura, 184.0)
	size = Vector2(custom_minimum_size.x, altura)
	position = Vector2(tela.x - size.x - 6, topo)
