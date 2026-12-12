class_name Mapa
extends RefCounted
## Um mapa gerado: para cada célula, o tileset (bioma) e se ela é do terreno alto (parede ou água)
## ou baixo (chão); mais as salas, os objetos e os pontos importantes. Só dados: quem desenha é a
## Estacao, quem decide é o GeradorMapa.

var largura := 0
var altura := 0
var biomas := PackedStringArray() # tileset de cada célula, linha a linha
var alto := PackedByteArray()      # 1 = terreno alto
var salas: Array[Dictionary] = []  # {nome, bioma, rect: Rect2i (interior), porta: Vector2i}
## {id, categoria, lugar ("chao", "parede", "porta"), celula: Vector2i, interacao: String}
var objetos: Array[Dictionary] = []
var inicio := Vector2i.ZERO
var npc := Vector2i.ZERO
var aurora := Vector2i.ZERO


func _init(l := 0, a := 0, bioma := "") -> void:
	largura = l
	altura = a
	biomas.resize(l * a)
	biomas.fill(bioma)
	alto.resize(l * a)
	alto.fill(1)


func dentro(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < largura and c.y < altura


func indice(c: Vector2i) -> int:
	return c.y * largura + c.x


func bioma(c: Vector2i) -> String:
	return biomas[indice(c)]


func e_alto(c: Vector2i) -> bool:
	return not dentro(c) or alto[indice(c)] == 1


func definir(c: Vector2i, novo_bioma: String, e_terreno_alto: bool) -> void:
	if dentro(c):
		biomas[indice(c)] = novo_bioma
		alto[indice(c)] = 1 if e_terreno_alto else 0


## Objeto que ocupa a célula (no chão ou numa porta), ou {}.
func objeto_em(c: Vector2i) -> Dictionary:
	for o in objetos:
		if o["celula"] == c and o["lugar"] != "parede":
			return o
	return {}


## Dá para pisar: terreno baixo e sem objeto sólido.
func andavel(c: Vector2i) -> bool:
	return dentro(c) and not e_alto(c) and objeto_em(c).is_empty()


## Células alcançáveis a pé a partir de `de` (4 vizinhos).
func alcancaveis(de: Vector2i) -> Dictionary:
	var vistos := {de: true}
	var fila: Array[Vector2i] = [de]
	while not fila.is_empty():
		var c: Vector2i = fila.pop_back()
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var v: Vector2i = c + d
			if not vistos.has(v) and andavel(v):
				vistos[v] = true
				fila.append(v)
	return vistos


func sala(nome: String) -> Dictionary:
	for s in salas:
		if s["nome"] == nome:
			return s
	return {}


## Prefere a frente da bancada. Se estiver ocupada, usa a lateral livre mais próxima.
func caminho_ate_bancada(origem: Vector2i, bancada: Vector2i, ocupada := Vector2i(-1, -1)) -> Array[Vector2i]:
	var frente := bancada + Vector2i.DOWN
	var visada := andavel(frente) and frente != ocupada
	var fila: Array[Vector2i] = [origem]
	var anterior := {origem: origem}
	var lateral := Vector2i(-1, -1)
	var indice := 0
	while indice < fila.size():
		var atual := fila[indice]
		if (atual - bancada).length_squared() == 1:
			if not visada or atual == frente:
				return _reconstituir(origem, atual, anterior)
			if not dentro(lateral):
				lateral = atual
		indice += 1
		for direcao in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var vizinha: Vector2i = atual + direcao
			if vizinha != ocupada and andavel(vizinha) and not anterior.has(vizinha):
				anterior[vizinha] = atual
				fila.append(vizinha)
	return _reconstituir(origem, lateral, anterior) if dentro(lateral) else []


func _reconstituir(origem: Vector2i, destino: Vector2i, anterior: Dictionary) -> Array[Vector2i]:
	var caminho: Array[Vector2i] = [destino]
	while destino != origem:
		destino = anterior[destino]
		caminho.push_front(destino)
	return caminho


func objetos_da(categoria: String) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for o in objetos:
		if o["categoria"] == categoria:
			lista.append(o)
	return lista
