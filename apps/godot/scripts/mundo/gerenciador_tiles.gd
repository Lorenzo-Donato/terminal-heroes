class_name GerenciadorTiles
extends RefCounted
## Gerenciador de tiles (M3): lê o manifesto de tools/tiles/importar_tiles.py e monta um TileSet
## com uma fonte por tileset, colisão nas peças de parede e de água, e o tipo de cada terreno.
## Também escolhe a peça certa para cada célula: a máscara dos 8 vizinhos (blob de 47) e, nas
## peças lisas, uma das variações (giradas e espelhadas no import) sorteada pela posição, para o
## chão não ficar repetitivo.

const MANIFESTO := "res://assets/tiles/tilesets.json"
const PASTA := "res://assets/tiles/"
const PECA := 32
## Recuo da colisão nas arestas de uma parede que dão para o chão: o contorno desenhado fica um
## pouco para dentro da célula, então a colisão acompanha o desenho.
const RECUO := 4.0

## Bits da máscara, iguais aos do importador.
const NO := 1
const N := 2
const NE := 4
const O := 8
const L := 16
const SO := 32
const S := 64
const SE := 128

static var _instancia: GerenciadorTiles

var dados := {}
var nomes := PackedStringArray()
var tileset: TileSet


static func centro(celula: Vector2i) -> Vector2:
	return Vector2(celula) * PECA + Vector2.ONE * (PECA / 2.0)


static func celula_de(ponto: Vector2) -> Vector2i:
	return Vector2i((ponto / PECA).floor())


static func carregar() -> GerenciadorTiles:
	if _instancia == null:
		_instancia = GerenciadorTiles.new()
	return _instancia


func _init() -> void:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(MANIFESTO)) != OK:
		push_error("manifesto de tiles inválido: " + MANIFESTO)
		return
	dados = json.data
	for nome in dados["tilesets"]:
		nomes.append(nome)
	nomes.sort()
	tileset = _construir()


func fonte(tileset_id: String) -> int:
	return nomes.find(tileset_id)


## "chao", "parede" ou "agua".
func tipo(tileset_id: String, alto: bool) -> String:
	return dados["tilesets"][tileset_id]["alto" if alto else "baixo"]["tipo"]


func solido(tileset_id: String, alto: bool) -> bool:
	return tipo(tileset_id, alto) != "chao"


## Máscara de 8 vizinhos com a regra do blob: um canto só conta com as duas arestas ligadas.
## `ligado` recebe (dx, dy) e diz se o vizinho naquela direção é do mesmo terreno alto.
static func mascara(ligado: Callable) -> int:
	var m := 0
	if ligado.call(0, -1): m |= N
	if ligado.call(-1, 0): m |= O
	if ligado.call(1, 0): m |= L
	if ligado.call(0, 1): m |= S
	if m & N and m & O and ligado.call(-1, -1): m |= NO
	if m & N and m & L and ligado.call(1, -1): m |= NE
	if m & S and m & O and ligado.call(-1, 1): m |= SO
	if m & S and m & L and ligado.call(1, 1): m |= SE
	return m


## Coordenadas no atlas da peça para uma célula. `alto` falso usa as variações do terreno baixo;
## alto com máscara 255 usa as variações do alto cheio; as outras máscaras têm peça única.
func peca(tileset_id: String, alto: bool, m: int, celula: Vector2i) -> Vector2i:
	var t: Dictionary = dados["tilesets"][tileset_id]
	var indice: int
	if not alto:
		indice = _piso(tileset_id, t["vazio"], celula)
	elif m == 255:
		indice = _sortear(t["cheio"], celula)
	else:
		indice = int(t["blob"][str(m)])
	var colunas := int(dados["colunas"])
	return Vector2i(indice % colunas, indice / colunas)


## Contorno de colisão de uma peça alta, em coordenadas relativas ao centro da peça.
static func poligono(m: int) -> PackedVector2Array:
	var meio := PECA / 2.0
	var esquerda := -meio + (0.0 if m & O else RECUO)
	var direita := meio - (0.0 if m & L else RECUO)
	var cima := -meio + (0.0 if m & N else RECUO)
	var baixo := meio - (0.0 if m & S else RECUO)
	var pontos := PackedVector2Array()
	_quina(pontos, Vector2(esquerda, cima), Vector2.DOWN, Vector2.RIGHT, m & (N | O) == 0)
	_quina(pontos, Vector2(direita, cima), Vector2.LEFT, Vector2.DOWN, m & (N | L) == 0)
	_quina(pontos, Vector2(direita, baixo), Vector2.UP, Vector2.LEFT, m & (S | L) == 0)
	_quina(pontos, Vector2(esquerda, baixo), Vector2.RIGHT, Vector2.UP, m & (S | O) == 0)
	return pontos


static func _quina(pontos: PackedVector2Array, vertice: Vector2, antes: Vector2, depois: Vector2, solta: bool) -> void:
	pontos.append(vertice + antes * 3.0 if solta else vertice)
	if solta:
		pontos.append(vertice + depois * 3.0)


static func _piso(id: String, variantes: Array, celula: Vector2i) -> int:
	# O atlas tem quatro giros e seus espelhos. Cada faixa de tábuas mantém o veio.
	if id == "taberna" and variantes.size() == 8:
		var transversal := int(celula.y in [2, 11])
		return int(variantes[transversal + 2 * (hash(celula) % 4)])
	if id == "mina":
		return int(variantes[hash(celula) % variantes.size()])
	return _sortear(variantes, celula)


## Sorteio estável pela posição: a mesma célula sempre recebe a mesma variação.
static func _sortear(lista: Array, celula: Vector2i) -> int:
	var h := absi((celula.x * 73856093) ^ (celula.y * 19349663))
	return int(lista[h % lista.size()])


func _construir() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(PECA, PECA)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "tipo")
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	var colunas := int(dados["colunas"])
	for i in nomes.size():
		var nome := nomes[i]
		var t: Dictionary = dados["tilesets"][nome]
		var fonte_atlas := TileSetAtlasSource.new()
		fonte_atlas.texture = load(PASTA + str(t["arquivo"]))
		fonte_atlas.texture_region_size = Vector2i(PECA, PECA)
		ts.add_source(fonte_atlas, i)
		var mascaras := {}
		for m in t["blob"]:
			mascaras[int(t["blob"][m])] = int(m)
		for indice in t["cheio"]:
			mascaras[int(indice)] = 255
		var total: int = t["blob"].size() + t["cheio"].size() + t["vazio"].size()
		for indice in total:
			var coords := Vector2i(indice % colunas, indice / colunas)
			fonte_atlas.create_tile(coords)
			var dados_peca := fonte_atlas.get_tile_data(coords, 0)
			var alto := mascaras.has(indice)
			dados_peca.set_custom_data("tipo", tipo(nome, alto))
			if solido(nome, alto):
				dados_peca.add_collision_polygon(0)
				dados_peca.set_collision_polygon_points(0, 0, poligono(mascaras.get(indice, 255)))
	return ts
