class_name GeradorMapa
extends RefCounted
## Gerador de mapas da estação (M3). A mesma semente sempre dá o mesmo mapa.
##
## 1. Mar em volta e uma ilha de neve com bordas irregulares (ruído + autômato celular), com
##    montes de neve espalhados.
## 2. A estação no meio da ilha: um retângulo dividido em salas (partição binária). Cada sala tem
##    o piso de um tileset; as paredes são o terreno alto do aço. Cada divisão ganha uma porta.
## 3. Objetos por regra: o CRT da missão e o pinguim na entrada, terminais no laboratório, cofres
##    no arquivo, a porta trancada e o painel na sala do servidor, câmeras e alarmes nas paredes.
## 4. Garantias: todo chão de sala (fora a do servidor, trancada) é alcançável a pé desde o
##    início, e nenhum objeto sólido tampa uma porta.

const MAR := "deep-dark-blue"
const NEVE := "antartic-field"
const PAREDE := "cold-blue-grey"
## Papéis das salas, na ordem em que são distribuídas, com o piso de cada uma.
const PAPEIS := [
	["entrada", "cold-blue-grey"],
	["laboratorio", "dark-green"],
	["arquivo", "warm-dark-brown"],
	["servidor", "dark-violet"],
	["deposito", "dirty-antartic-industrial"],
	["caverna", "dark-frozen"],
]
const SALA_MINIMA := Vector2i(7, 6)

var _rng := RandomNumberGenerator.new()
var _objetos := {}


static func gerar(semente := 7, largura := 52, altura := 36) -> Mapa:
	var g := GeradorMapa.new()
	return g._gerar(semente, largura, altura)


func _gerar(semente: int, largura: int, altura: int) -> Mapa:
	_rng.seed = semente
	_carregar_objetos()
	var mapa := Mapa.new(largura, altura, MAR)
	_ilha(mapa, semente)
	var predio := Rect2i(int(largura / 2.0) - 13, int(altura / 2.0) - 8, 26, 16)
	_predio(mapa, predio)
	_mobiliar(mapa)
	return mapa


# --- 1. ilha ---

func _ilha(mapa: Mapa, semente: int) -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = semente
	ruido.frequency = 0.08
	var centro := Vector2(mapa.largura, mapa.altura) / 2.0
	var raio := Vector2(mapa.largura * 0.42, mapa.altura * 0.40)
	for y in mapa.altura:
		for x in mapa.largura:
			var d := ((Vector2(x, y) - centro) / raio).length()
			if d + ruido.get_noise_2d(x, y) * 0.35 < 1.0:
				mapa.definir(Vector2i(x, y), NEVE, false)
	for _passo in 2:
		_suavizar(mapa)
	# Borda do mapa sempre mar, para a ilha não encostar no limite da câmera.
	for y in mapa.altura:
		for x in mapa.largura:
			if x < 2 or y < 2 or x >= mapa.largura - 2 or y >= mapa.altura - 2:
				mapa.definir(Vector2i(x, y), MAR, true)
	# Montes de neve: terreno alto do tileset de neve, longe do centro.
	ruido.seed = semente + 1
	ruido.frequency = 0.18
	for y in mapa.altura:
		for x in mapa.largura:
			var c := Vector2i(x, y)
			if mapa.bioma(c) == NEVE and ruido.get_noise_2d(x, y) > 0.45:
				mapa.definir(c, NEVE, true)


func _suavizar(mapa: Mapa) -> void:
	var terra := PackedByteArray()
	terra.resize(mapa.largura * mapa.altura)
	for y in mapa.altura:
		for x in mapa.largura:
			var vizinhos := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var v := Vector2i(x + dx, y + dy)
					if mapa.dentro(v) and mapa.bioma(v) != MAR:
						vizinhos += 1
			terra[y * mapa.largura + x] = 1 if vizinhos >= 5 else 0
	for y in mapa.altura:
		for x in mapa.largura:
			var c := Vector2i(x, y)
			if terra[mapa.indice(c)] == 1:
				mapa.definir(c, NEVE, false)
			else:
				mapa.definir(c, MAR, true)


# --- 2. prédio ---

func _predio(mapa: Mapa, predio: Rect2i) -> void:
	# Chão de neve batida em volta do prédio, para a entrada nunca dar no mar.
	for y in range(predio.position.y - 3, predio.end.y + 4):
		for x in range(predio.position.x - 3, predio.end.x + 3):
			mapa.definir(Vector2i(x, y), NEVE, false)
	var folhas: Array[Rect2i] = []
	_dividir(Rect2i(predio.position + Vector2i.ONE, predio.size - Vector2i(2, 2)), folhas, 0)
	# Paredes: o prédio inteiro é alto; o interior das salas vira chão.
	for y in range(predio.position.y, predio.end.y):
		for x in range(predio.position.x, predio.end.x):
			mapa.definir(Vector2i(x, y), PAREDE, true)
	folhas.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.end.y > b.end.y or (a.end.y == b.end.y and a.position.x < b.position.x))
	var papeis: Array = []
	for i in folhas.size():
		papeis.append(PAPEIS[mini(i, PAPEIS.size() - 1)])
	var vizinhas := _vizinhancas(folhas)
	_servidor_numa_ponta(papeis, vizinhas, folhas.size())
	for i in folhas.size():
		var r := folhas[i]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				mapa.definir(Vector2i(x, y), papeis[i][1], false)
		mapa.salas.append({"nome": papeis[i][0], "bioma": papeis[i][1], "rect": r})
	var portas_servidor := _abrir_portas(mapa, papeis, vizinhas)
	# Entrada principal: na parede de baixo da sala de entrada.
	var entrada := mapa.sala("entrada")
	var re: Rect2i = entrada["rect"]
	var porta_entrada := Vector2i(re.position.x + re.size.x / 2, re.end.y)
	mapa.definir(porta_entrada, "cold-blue-grey", false)
	entrada["porta"] = porta_entrada
	mapa.inicio = porta_entrada + Vector2i(0, 2)
	# A sala do servidor fica atrás de portas trancadas (todas as que dão nela).
	var servidor := mapa.sala("servidor")
	if not servidor.is_empty() and not portas_servidor.is_empty():
		servidor["porta"] = portas_servidor[0]
		servidor["portas"] = portas_servidor


## Portas internas: uma árvore que liga as salas abertas a partir da entrada, sem passar pelo
## servidor; depois uma porta (trancada) entre o servidor e uma sala vizinha. Devolve as portas
## do servidor.
func _abrir_portas(mapa: Mapa, papeis: Array, vizinhas: Dictionary) -> Array[Vector2i]:
	var servidor_i := _indice_de(papeis, "servidor")
	var ligadas := {0: true}
	var fila: Array[int] = [0]
	while not fila.is_empty():
		var a: int = fila.pop_front()
		var proximas: Array = vizinhas.keys().filter(func(par: Vector2i) -> bool: return a in [par.x, par.y])
		_embaralhar(proximas)
		for par: Vector2i in proximas:
			var b := par.y if par.x == a else par.x
			if b == servidor_i or ligadas.has(b):
				continue
			_abrir_porta(mapa, vizinhas[par], papeis[a][1])
			ligadas[b] = true
			fila.append(b)
	var portas_servidor: Array[Vector2i] = []
	if servidor_i >= 0:
		var pares: Array = vizinhas.keys().filter(func(par: Vector2i) -> bool: return servidor_i in [par.x, par.y])
		if not pares.is_empty():
			var par: Vector2i = pares[_rng.randi_range(0, pares.size() - 1)]
			var outra := par.y if par.x == servidor_i else par.x
			portas_servidor.append(_abrir_porta(mapa, vizinhas[par], papeis[outra][1]))
	return portas_servidor


## Partição binária: corta o retângulo enquanto der para fazer duas salas mínimas.
func _dividir(r: Rect2i, folhas: Array[Rect2i], profundidade: int) -> void:
	var pode_vertical := r.size.x >= SALA_MINIMA.x * 2 + 1
	var pode_horizontal := r.size.y >= SALA_MINIMA.y * 2 + 1
	if profundidade >= 3 or not (pode_vertical or pode_horizontal):
		folhas.append(r)
		return
	var vertical := pode_vertical and (not pode_horizontal or r.size.x >= r.size.y)
	if vertical:
		var x := _rng.randi_range(r.position.x + SALA_MINIMA.x, r.end.x - SALA_MINIMA.x - 1)
		var a := Rect2i(r.position, Vector2i(x - r.position.x, r.size.y))
		var b := Rect2i(Vector2i(x + 1, r.position.y), Vector2i(r.end.x - x - 1, r.size.y))
		_dividir(a, folhas, profundidade + 1)
		_dividir(b, folhas, profundidade + 1)
	else:
		var y := _rng.randi_range(r.position.y + SALA_MINIMA.y, r.end.y - SALA_MINIMA.y - 1)
		var a := Rect2i(r.position, Vector2i(r.size.x, y - r.position.y))
		var b := Rect2i(Vector2i(r.position.x, y + 1), Vector2i(r.size.x, r.end.y - y - 1))
		_dividir(a, folhas, profundidade + 1)
		_dividir(b, folhas, profundidade + 1)


## Para cada par de salas encostadas (só uma parede no meio), as células dessa parede que
## podem virar porta. Chave: Vector2i(i, j) com i < j.
func _vizinhancas(folhas: Array[Rect2i]) -> Dictionary:
	var pares := {}
	for i in folhas.size():
		for j in range(i + 1, folhas.size()):
			var a := folhas[i]
			var b := folhas[j]
			var celulas: Array[Vector2i] = []
			if a.end.x + 1 == b.position.x or b.end.x + 1 == a.position.x:
				var x := a.end.x if a.end.x + 1 == b.position.x else b.end.x
				for y in range(maxi(a.position.y, b.position.y) + 1, mini(a.end.y, b.end.y) - 1):
					celulas.append(Vector2i(x, y))
			elif a.end.y + 1 == b.position.y or b.end.y + 1 == a.position.y:
				var y := a.end.y if a.end.y + 1 == b.position.y else b.end.y
				for x in range(maxi(a.position.x, b.position.x) + 1, mini(a.end.x, b.end.x) - 1):
					celulas.append(Vector2i(x, y))
			if not celulas.is_empty():
				pares[Vector2i(i, j)] = celulas
	return pares


func _indice_de(papeis: Array, nome: String) -> int:
	for i in papeis.size():
		if papeis[i][0] == nome:
			return i
	return -1


## Sem o servidor, as outras salas continuam ligadas entre si?
static func _ligadas_sem(vizinhas: Dictionary, total: int, fora: int) -> bool:
	var vistos := {0: true}
	var fila: Array[int] = [0]
	while not fila.is_empty():
		var a: int = fila.pop_back()
		for par: Vector2i in vizinhas:
			if a in [par.x, par.y]:
				var b := par.y if par.x == a else par.x
				if b != fora and not vistos.has(b):
					vistos[b] = true
					fila.append(b)
	return vistos.size() == total - (1 if fora >= 0 else 0)


## Se trancar o servidor isolaria alguma sala, troca o papel dele com uma sala que fica numa ponta.
func _servidor_numa_ponta(papeis: Array, vizinhas: Dictionary, total: int) -> void:
	var s := _indice_de(papeis, "servidor")
	if s < 0 or _ligadas_sem(vizinhas, total, s):
		return
	for j in range(total - 1, 0, -1):
		if j != s and _ligadas_sem(vizinhas, total, j):
			var troca: Array = papeis[s]
			papeis[s] = papeis[j]
			papeis[j] = troca
			return


func _abrir_porta(mapa: Mapa, celulas: Array, bioma: String) -> Vector2i:
	var porta: Vector2i = celulas[_rng.randi_range(0, celulas.size() - 1)]
	mapa.definir(porta, bioma, false)
	return porta


# --- 3. objetos ---

func _carregar_objetos() -> void:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string("res://assets/objetos/objetos.json")) != OK:
		push_error("manifesto de objetos inválido")
		return
	for o in json.data["objetos"]:
		if not _objetos.has(o["categoria"]):
			_objetos[o["categoria"]] = []
		_objetos[o["categoria"]].append(o)


func _variante(categoria: String) -> Dictionary:
	var lista: Array = _objetos.get(categoria, [])
	return lista[_rng.randi_range(0, lista.size() - 1)] if not lista.is_empty() else {}


func _por(mapa: Mapa, categoria: String, celula: Vector2i, interacao := "") -> Dictionary:
	var modelo := _variante(categoria)
	if modelo.is_empty():
		return {}
	var o := {"id": modelo["id"], "categoria": categoria, "lugar": modelo["lugar"], "celula": celula, "interacao": interacao}
	if modelo["lugar"] == "porta":
		# Parede em cima e embaixo: a porta está numa parede vertical e o portão aparece de lado.
		o["vertical"] = mapa.e_alto(celula + Vector2i.UP) and mapa.e_alto(celula + Vector2i.DOWN)
	mapa.objetos.append(o)
	return o


## Células de portas e as vizinhas delas: nada sólido entra ali.
func _perto_de_porta(mapa: Mapa, c: Vector2i) -> bool:
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var v: Vector2i = c + d
		if mapa.dentro(v) and not mapa.e_alto(v) and _e_porta(mapa, v):
			return true
	return _e_porta(mapa, c)


## Uma porta é um chão com parede dos dois lados opostos.
func _e_porta(mapa: Mapa, c: Vector2i) -> bool:
	if mapa.e_alto(c):
		return false
	var parede := func(d: Vector2i) -> bool: return mapa.e_alto(c + d) and mapa.bioma(c + d) == PAREDE
	return (parede.call(Vector2i.LEFT) and parede.call(Vector2i.RIGHT)) or (parede.call(Vector2i.UP) and parede.call(Vector2i.DOWN))


## Põe um objeto de chão encostado na parede de cima da sala, sem tampar porta nem caminho.
func _encostar(mapa: Mapa, s: Dictionary, categoria: String, interacao := "", coluna := -1) -> Dictionary:
	var r: Rect2i = s["rect"]
	var colunas: Array[int] = []
	if coluna >= 0:
		colunas.append(coluna)
	else:
		for x in range(r.position.x + 1, r.end.x - 1):
			colunas.append(x)
		_embaralhar(colunas)
	for x in colunas:
		var c := Vector2i(x, r.position.y)
		if interacao.begins_with("pc-") and not mapa.andavel(c + Vector2i.DOWN):
			continue
		if mapa.andavel(c) and not _perto_de_porta(mapa, c):
			var o := _por(mapa, categoria, c, interacao)
			if _caminhos_ok(mapa):
				return o
			mapa.objetos.erase(o)
	return {}


func _embaralhar(lista: Array) -> void:
	for i in range(lista.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t = lista[i]
		lista[i] = lista[j]
		lista[j] = t


func _mobiliar(mapa: Mapa) -> void:
	var entrada := mapa.sala("entrada")
	var re: Rect2i = entrada["rect"]
	_encostar(mapa, entrada, "crt", "crt", re.position.x + 2)
	if mapa.objetos_da("crt").is_empty():
		_encostar(mapa, entrada, "crt", "crt")
	mapa.npc = Vector2i(re.end.x - 3, re.position.y + 2)
	var laboratorio := mapa.sala("laboratorio")
	if not laboratorio.is_empty():
		for bancada in ["pc-edicao", "pc-revisao", "pc-aurora"]:
			_encostar(mapa, laboratorio, "terminal", bancada)
		_encostar(mapa, laboratorio, "radio", "radio")
		var sala: Rect2i = laboratorio["rect"]
		mapa.aurora = sala.get_center()
	if mapa.objetos_da("radio").is_empty():
		_encostar(mapa, entrada, "radio", "radio")
	var arquivo := mapa.sala("arquivo")
	if not arquivo.is_empty():
		for _i in 3:
			_encostar(mapa, arquivo, "cofre")
	var servidor := mapa.sala("servidor")
	if not servidor.is_empty():
		for _i in 2:
			_encostar(mapa, servidor, "terminal")
		_encostar(mapa, servidor, "cofre")
		for porta in servidor.get("portas", []):
			_por(mapa, "portao", porta, "porta")
		if servidor.has("porta"):
			var painel := _parede_ao_lado(mapa, servidor["porta"])
			if painel != servidor["porta"]:
				_por(mapa, "painel", painel, "painel")
	# Câmeras e alarmes nas paredes de cima das salas, longe das portas.
	for s in mapa.salas:
		var r: Rect2i = s["rect"]
		var topo := Vector2i(r.end.x - 2, r.position.y - 1)
		if mapa.e_alto(topo):
			_por(mapa, "camera", topo)
		var alarme := Vector2i(r.position.x + 1, r.position.y - 1)
		if mapa.e_alto(alarme) and alarme != topo and s["nome"] in ["servidor", "entrada"]:
			_por(mapa, "alarme", alarme)


## Uma célula de parede ao lado de uma porta, para o painel.
func _parede_ao_lado(mapa: Mapa, porta: Vector2i) -> Vector2i:
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if mapa.e_alto(porta + d) and mapa.bioma(porta + d) == PAREDE:
			return porta + d
	return porta


## Todo chão das salas abertas continua alcançável desde o início.
func _caminhos_ok(mapa: Mapa) -> bool:
	return GeradorMapa.salas_inalcancaveis(mapa).is_empty()


## Nomes das salas (fora a do servidor, que é trancada) com algum chão livre fora do alcance.
static func salas_inalcancaveis(mapa: Mapa) -> PackedStringArray:
	var alcance := mapa.alcancaveis(mapa.inicio)
	var faltam := PackedStringArray()
	for s in mapa.salas:
		if s["nome"] == "servidor":
			continue
		var r: Rect2i = s["rect"]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var c := Vector2i(x, y)
				if mapa.andavel(c) and not alcance.has(c):
					faltam.append(s["nome"])
					break
			if s["nome"] in faltam:
				break
	return faltam
