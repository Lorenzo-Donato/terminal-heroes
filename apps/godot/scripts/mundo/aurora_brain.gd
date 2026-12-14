class_name AuroraBrain
extends Node
## Uma ação de laboratório autorizada pelo manifesto. A resposta real orienta a fala.

signal mudou

const SONDA := "amostra-aurora"
const COMPUTADOR := "pc-aurora"
const DURACAO_DIGITACAO := 1.2
enum Estado { INICIO, ANDANDO, AGUARDANDO, PROGRAMANDO, TESTANDO, AMOSTRA, ENTREGA, INDISPONIVEL }

var estado := Estado.INICIO:
	set(valor):
		if estado == valor:
			return
		estado = valor
		mudou.emit()
var pinguim: Pinguim
var jogador: Pinguim
var brain: PenguinBrain
var missao: String
var conversando := false
var _trajeto: Array[Vector2i] = []
var _mapa: Mapa
var _bancada := Vector2i.ZERO
var _travada := 0.0
var _posicao_anterior := Vector2.ZERO
var _laboratorio_aberto := false
var _prazo := 0.0
var _visor: Label


func _ready() -> void:
	if pinguim == null:
		return
	brain.disponivel.connect(laboratorio_aberto)
	brain.confirmada.connect(observar)
	brain.expirou.connect(_expirar)
	_visor = Label.new()
	_visor.text = "awk '$2 == \"ativa\" { print $1 }'"
	_visor.position = Vector2(-66, -46)
	_visor.add_theme_font_size_override("font_size", 8)
	_visor.add_theme_color_override("font_outline_color", Color("#112825"))
	_visor.add_theme_constant_override("outline_size", 4)
	_visor.hide()
	pinguim.add_child(_visor)


func iniciar(mapa: Mapa) -> void:
	if estado == Estado.INDISPONIVEL and _laboratorio_aberto:
		_testar()
	if estado != Estado.INICIO:
		return
	for objeto in mapa.objetos_da("terminal"):
		if objeto["interacao"] == COMPUTADOR:
			_bancada = objeto["celula"]
			break
	if _bancada == Vector2i.ZERO:
		return
	_mapa = mapa
	_refazer_trajeto()
	estado = Estado.ANDANDO


func _refazer_trajeto() -> void:
	var origem := GerenciadorTiles.celula_de(pinguim.position)
	var ocupada := GerenciadorTiles.celula_de(jogador.position) if jogador != null else Vector2i(-1, -1)
	_trajeto = _mapa.caminho_ate_bancada(origem, _bancada, ocupada)


func _expirar(id: String) -> void:
	if id == missao:
		reiniciar()
		if brain.apoio("Aurora") != null:
			_laboratorio_aberto = true
			estado = Estado.INDISPONIVEL


func laboratorio_aberto(id: String) -> void:
	if id != missao:
		return
	_laboratorio_aberto = true
	if estado == Estado.AGUARDANDO or estado == Estado.INDISPONIVEL:
		_testar()


func _physics_process(delta: float) -> void:
	if estado == Estado.PROGRAMANDO or estado == Estado.TESTANDO:
		_prazo -= delta
		if estado == Estado.PROGRAMANDO:
			_visor.visible_ratio = 1.0 - clampf(_prazo / DURACAO_DIGITACAO, 0.0, 1.0)
			if _prazo <= 0.0:
				_executar_sonda()
		elif _prazo <= 0.0:
			estado = Estado.INDISPONIVEL
			_visor.hide()
	if estado != Estado.ANDANDO:
		return
	_caminhar(delta)


func _caminhar(delta: float) -> void:
	if conversando:
		pinguim.entrada = Vector2.ZERO
		return
	_travada = _travada + delta if pinguim.position.distance_squared_to(_posicao_anterior) < 0.01 else 0.0
	_posicao_anterior = pinguim.position
	if _travada >= 0.5:
		_refazer_trajeto()
		_travada = 0.0
	if _trajeto.is_empty():
		pinguim.entrada = Vector2.ZERO
		return
	var destino := GerenciadorTiles.centro(_trajeto.front())
	var deslocamento := destino - pinguim.position
	if deslocamento.length() > 1.0:
		pinguim.entrada = deslocamento.limit_length(pinguim.velocidade * delta) / (pinguim.velocidade * delta)
		return
	_trajeto.pop_front()
	if _trajeto.is_empty():
		pinguim.position = destino
		pinguim.entrada = Vector2.ZERO
		pinguim.direcao = Pinguins.direcao_de(GerenciadorTiles.centro(_bancada) - destino)
		estado = Estado.AGUARDANDO
		if _laboratorio_aberto:
			_testar()


func _testar() -> void:
	if brain.apoio("Aurora") == null:
		estado = Estado.INDISPONIVEL
		return
	estado = Estado.PROGRAMANDO
	_prazo = DURACAO_DIGITACAO
	_visor.visible_characters = 0
	_visor.show()


func _executar_sonda() -> void:
	estado = Estado.TESTANDO
	_prazo = 20.0
	if not brain.consultar("Aurora"):
		estado = Estado.INDISPONIVEL
		_visor.hide()


func observar(resposta: Dictionary) -> void:
	if estado < Estado.TESTANDO or resposta.get("missao") != missao or resposta.get("tipo") != "validacao":
		return
	var sondas: Variant = resposta.get("sondas")
	if not sondas is Dictionary:
		return
	if sondas.get(SONDA) == true:
		var objetivos: Variant = resposta.get("objetivos")
		var observados: Variant = resposta.get("observados")
		if EstadoObjetivos.validacao_valida(resposta, 2) and observados is Array and observados[0]:
			estado = Estado.ENTREGA if objetivos[0] else Estado.AMOSTRA
			_visor.hide()
	elif sondas.get(SONDA) == false:
		estado = Estado.INDISPONIVEL
		_visor.hide()


func reiniciar() -> void:
	_laboratorio_aberto = false
	if estado >= Estado.PROGRAMANDO:
		estado = Estado.AGUARDANDO
		_visor.hide()


func fala(concluida: bool) -> String:
	if concluida:
		return CatalogoIdiomas.localizar("", "estacao", "aurora.entregue")
	var chave: String = ["inicio", "andando", "aguardando", "testando", "testando", "amostra", "revisar", "indisponivel"][estado]
	return CatalogoIdiomas.localizar("", "estacao", "aurora." + chave)


func orientacao(identidade: String) -> String:
	var chave := "revisar" if estado == Estado.ENTREGA else "editar"
	if identidade == "pc-revisao" and estado != Estado.ENTREGA:
		chave = "aguardar_entrega"
	elif identidade == "pc-edicao" and estado in [Estado.PROGRAMANDO, Estado.TESTANDO]:
		chave = "testando"
	elif identidade == "pc-edicao" and estado == Estado.AMOSTRA:
		chave = "amostra"
	return CatalogoIdiomas.localizar("", "estacao", "aurora.painel." + chave)
