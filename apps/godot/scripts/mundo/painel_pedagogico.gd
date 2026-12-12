class_name PainelPedagogico
extends PanelContainer

@onready var titulo: Label = $Coluna/Titulo
@onready var atual: Label = $Coluna/Atual
@onready var leitura: ScrollContainer = $Coluna/Leitura
@onready var intro: Label = $Coluna/Leitura/Conteudo/Introducao
@onready var lista: Label = $Coluna/Leitura/Conteudo/Lista
@onready var conceitos: Label = $Coluna/Leitura/Conteudo/Conceitos
@onready var dica: Label = $Coluna/Dica
@onready var passos: Button = $Coluna/Passos
@onready var proxima: Button = $Coluna/Proxima


func _ready() -> void:
	$Coluna/Atalhos.text = Configuracoes.localizar("Ler painel: Ctrl+Shift+PgUp/PgDn")


func apresentar(estudo: ContextoPedagogico, contexto: Dictionary, completa: bool, identidade: String,
		orientacao: String, tem_proxima: bool) -> void:
	titulo.text = _titulo(estudo, contexto, identidade)
	_preencher_leitura(estudo, completa)
	dica.text = orientacao if estudo.dica.is_empty() else estudo.dica
	dica.visible = not dica.text.is_empty()
	passos.visible = not identidade.is_empty() and not estudo.texto("primeiros_passos").is_empty()
	passos.text = Configuracoes.localizar("Fechar primeiros passos") if estudo.primeiros_passos else Configuracoes.localizar("Primeiros passos (Ctrl+Shift+B)")
	proxima.visible = tem_proxima
	if tem_proxima:
		proxima.text = Configuracoes.localizar("Próxima atividade (Ctrl+Shift+N)")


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
	for i in objetivos.size():
		linhas.append(("✓ " if estudo.objetivos.cumprido(i) else "• ") + str(objetivos[i]))
	if completa:
		linhas.append(Campanha.resultado(estudo.missao))
	lista.text = "\n".join(linhas)
	atual.text = _passo_atual(estudo, completa)
	var secoes := PackedStringArray([estudo.introducao(), estudo.texto("entrada")])
	if estudo.primeiros_passos:
		secoes.insert(0, estudo.texto("primeiros_passos"))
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
	return "%d/%d · %s" % [total - estudo.restantes(), total, texto]


func rolar(direcao: int) -> void:
	if visible:
		leitura.scroll_vertical += direcao * maxi(24, int(leitura.size.y) - 12)


func posicionar(tela: Vector2, topo: float, aberto: bool) -> void:
	var altura := tela.y - topo - 5.0
	if not aberto:
		altura = minf(altura, 184.0)
	size = Vector2(custom_minimum_size.x, altura)
	position = Vector2(tela.x - size.x - 6, topo)
