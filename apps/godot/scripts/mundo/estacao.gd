class_name Estacao
extends Node2D
## A estação polar (M3): mapa gerado pelo GeradorMapa, desenhado com o GerenciadorTiles (paredes
## e água colidem), objetos do PixelLab e os pinguins. O jogador anda em 8 direções, a câmera o
## segue presa ao mapa, e quatro coisas respondem ao botão de interagir: o CRT (abre o terminal
## vivo), o pinguim da estação (conversa), a porta trancada do servidor e o painel ao lado dela.

const ALCANCE := 40.0 # dos pés do jogador até o centro da célula do objeto

const COR_TELA := Color("#0c1612")
const COR_FOSFORO := Color("#85c78a")

const FALAS := {
	"npc": "Bem-vindo à estação Antarctica! Aquele CRT bege fala com o servidor. Experimenta um ls.",
	"porta": "Trancada. Uma placa diz: \"Sala do servidor. Só com permissão.\"",
	"painel": "O painel pisca: ACESSO NEGADO. Quem tem permissão para abrir isto?",
}
const DICAS := {
	"crt": "E: usar o terminal",
	"npc": "E: conversar",
	"porta": "E: abrir a porta",
	"painel": "E: ler o painel",
}

## Semente do mapa: a mesma semente, a mesma estação.
@export var semente := 7

var mapa: Mapa
var tiles: GerenciadorTiles
var terreno: TileMapLayer
var jogador: Pinguim
var npc: Pinguim
## Coisas com que se interage: nome, ponto (centro da célula) e dica.
var interativos: Array[Dictionary] = []
var _dica: Label
var _caixa: PanelContainer
var _fala: Label


func _ready() -> void:
	Controles.registrar()
	y_sort_enabled = true
	tiles = GerenciadorTiles.carregar()
	mapa = GeradorMapa.gerar(semente)
	_desenhar_terreno()
	for info in mapa.objetos:
		add_child(Objeto.criar(info))
	npc = _criar_pinguim("peng-npc", centro(mapa.npc), 0)
	jogador = _criar_pinguim("peng-000", centro(mapa.inicio), 4)
	jogador.controlado = true
	_criar_camera()
	interativos.append({"nome": "npc", "ponto": npc.position, "dica": DICAS["npc"]})
	for info in mapa.objetos:
		if not str(info["interacao"]).is_empty():
			interativos.append({"nome": info["interacao"], "ponto": centro(info["celula"]), "dica": DICAS[info["interacao"]]})
	_criar_interface()


## Centro de uma célula em pixels (os pés de quem está nela).
static func centro(celula: Vector2i) -> Vector2:
	return Vector2(celula) * GerenciadorTiles.PECA + Vector2.ONE * (GerenciadorTiles.PECA / 2.0)


func celula_de(ponto: Vector2) -> Vector2i:
	return Vector2i((ponto / GerenciadorTiles.PECA).floor())


func _desenhar_terreno() -> void:
	terreno = TileMapLayer.new()
	terreno.name = "Terreno"
	terreno.tile_set = tiles.tileset
	terreno.z_index = -10 # sempre embaixo dos objetos e pinguins, que se ordenam por Y
	add_child(terreno)
	for y in mapa.altura:
		for x in mapa.largura:
			var c := Vector2i(x, y)
			var bioma := mapa.bioma(c)
			var alto := mapa.e_alto(c)
			var m := 0
			if alto:
				var tipo_alto := tiles.tipo(bioma, true)
				m = GerenciadorTiles.mascara(func(dx: int, dy: int) -> bool: return _liga(c + Vector2i(dx, dy), tipo_alto))
			terreno.set_cell(c, tiles.fonte(bioma), tiles.peca(bioma, alto, m, c))


## Um vizinho liga com uma célula alta quando também é alto do mesmo tipo (parede com parede,
## água com água), mesmo sendo de outro tileset. Fora do mapa conta como ligado.
func _liga(c: Vector2i, tipo_alto: String) -> bool:
	if not mapa.dentro(c):
		return true
	return mapa.e_alto(c) and tiles.tipo(mapa.bioma(c), true) == tipo_alto


func _process(_delta: float) -> void:
	var alvo := interativo_perto()
	_dica.text = "" if alvo.is_empty() or _caixa.visible else str(alvo["dica"])
	if _caixa.visible and alvo.is_empty():
		_caixa.hide()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("interagir"):
		interagir()
		get_viewport().set_input_as_handled()


## O interativo mais perto dos pés do jogador, dentro do alcance, ou {}.
func interativo_perto() -> Dictionary:
	var indice := mais_proximo(jogador.position, interativos.map(func(i: Dictionary) -> Vector2: return i["ponto"]), ALCANCE)
	return {} if indice < 0 else interativos[indice]


## Índice do ponto mais perto de `origem` a no máximo `alcance`, ou -1.
static func mais_proximo(origem: Vector2, pontos: Array, alcance: float) -> int:
	var melhor := -1
	var menor := alcance
	for i in pontos.size():
		var distancia := origem.distance_to(pontos[i])
		if distancia <= menor:
			melhor = i
			menor = distancia
	return melhor


## Faz o que o objeto perto faz. Devolve o nome do objeto, ou "" se não havia nenhum.
func interagir() -> String:
	if _caixa.visible:
		_caixa.hide()
		return ""
	var alvo := interativo_perto()
	if alvo.is_empty():
		return ""
	var nome: String = alvo["nome"]
	if nome == "crt":
		get_tree().change_scene_to_file.call_deferred("res://cenas/terminal.tscn")
	else:
		if nome == "npc":
			npc.direcao = Pinguins.direcao_de(jogador.position - npc.position)
		_fala.text = FALAS[nome]
		_caixa.show()
	return nome


func fala_visivel() -> String:
	return _fala.text if _caixa.visible else ""


func _criar_pinguim(personagem: String, posicao: Vector2, direcao: int) -> Pinguim:
	var p := Pinguim.new()
	p.personagem = personagem
	p.position = posicao
	p.direcao = direcao
	add_child(p)
	return p


func _criar_camera() -> void:
	var camera := Camera2D.new()
	camera.name = "Camera"
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = mapa.largura * GerenciadorTiles.PECA
	camera.limit_bottom = mapa.altura * GerenciadorTiles.PECA
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	jogador.add_child(camera)
	camera.make_current()


func _criar_interface() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	_dica = Label.new()
	_dica.add_theme_font_size_override("font_size", 10)
	_dica.add_theme_color_override("font_color", COR_FOSFORO)
	_dica.position = Vector2(8, 340)
	camada.add_child(_dica)
	_caixa = PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(COR_TELA, 0.92)
	estilo.border_color = COR_FOSFORO
	estilo.set_border_width_all(1)
	estilo.set_content_margin_all(8)
	_caixa.add_theme_stylebox_override("panel", estilo)
	_caixa.position = Vector2(40, 280)
	_caixa.custom_minimum_size = Vector2(560, 0)
	_fala = Label.new()
	_fala.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fala.add_theme_font_size_override("font_size", 10)
	_fala.add_theme_color_override("font_color", Color("#d5e9c2"))
	_caixa.add_child(_fala)
	_caixa.hide()
	camada.add_child(_caixa)
