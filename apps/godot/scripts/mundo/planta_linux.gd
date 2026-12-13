class_name PlantaLinux
extends RefCounted
## O corredor central é /. Cada porta liga uma pasta ao seu pai, nunca a uma irmã.
const NORTE := ["/boot", "/bin", "/sbin", "/lib", "/home", "/etc", "/usr", "/opt", "/mnt", "/media"]
const SUL := ["/sys", "/proc", "/dev", "/run", "/tmp", "/var", "/srv", "/root"]
const MARCOS := ["/home", "/", "/var/log", "/home/penguin"]
const PISOS := ["dark-green", "dark-violet", "warm-dark-brown", "dirty-antartic-industrial"]
const LARGURA := 74
const ALTURA := 36
const RAIZ := Rect2i(2, 16, 69, 4)


static func gerar() -> Mapa:
	var mapa := Mapa.new(LARGURA, ALTURA, GeradorMapa.PAREDE)
	_sala(mapa, "/", RAIZ, RAIZ.get_center(), "cold-blue-grey")
	for i in NORTE.size():
		_ramo(mapa, NORTE[i], i, true)
	for i in SUL.size():
		_ramo(mapa, SUL[i], i + 1, false)
	var casa: Rect2i = mapa.sala("/home/penguin").rect
	mapa.inicio = casa.get_center()
	return mapa


static func _ramo(mapa: Mapa, nome: String, coluna: int, norte: bool) -> void:
	var x := 2 + coluna * 7
	var porta := Vector2i(x + 3, 15 if norte else 20)
	var area := Rect2i(x, 10 if norte else 21, 6, 5)
	var piso: String = PISOS[(coluna + int(norte)) % PISOS.size()]
	_sala(mapa, nome, area, porta, piso)
	if nome == "/root":
		mapa.definir(porta, GeradorMapa.PAREDE, true)
	var filha: String = {"/home": "/home/penguin", "/usr": "/usr/local", "/var": "/var/log"}.get(nome, "")
	if not filha.is_empty():
		_sala(mapa, filha, Rect2i(x, 4 if norte else 27, 6, 5),
			Vector2i(x + 3, 9 if norte else 26), "warm-dark-brown")


static func _sala(mapa: Mapa, nome: String, area: Rect2i, porta: Vector2i, piso: String) -> void:
	mapa.salas.append({"nome": nome, "rect": area, "porta": porta, "bioma": piso})
	mapa.definir(porta, piso, false)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			mapa.definir(Vector2i(x, y), piso, false)
	var modelo := "cofre-00"
	if nome in ["/bin", "/sbin", "/usr", "/home/penguin", "/proc", "/var/log"]:
		modelo = "crt-00"
	elif nome in ["/etc", "/sys", "/run", "/boot"]:
		modelo = "painel-00"
	elif nome in ["/dev", "/srv", "/media"]:
		modelo = "radio-00"
	var canto := area.position + Vector2i(1, 1)
	_objeto(mapa, modelo, canto)
	if nome != "/":
		_objeto(mapa, "terminal-01" if modelo == "cofre-00" else "cofre-01", canto + Vector2i(3, 0))


static func _objeto(mapa: Mapa, modelo: String, ponto: Vector2i) -> void:
	mapa.objetos.append({"id": modelo, "categoria": modelo.get_slice("-", 0),
		"celula": ponto, "lugar": "chao", "interacao": ""})


static func pasta(mapa: Mapa, ponto: Vector2i) -> String:
	for sala in mapa.salas:
		if sala.rect.has_point(ponto) or sala.porta == ponto:
			return sala.nome
	return "/"


static func pai(nome: String) -> String:
	return nome.left(nome.rfind("/")) if nome.count("/") > 1 else "/"


## Próxima porta na árvore, mesmo que o visitante tenha entrado no ramo errado.
static func direcao(mapa: Mapa, ponto: Vector2i, alvo: String) -> String:
	var atual := pasta(mapa, ponto)
	var caminho := alvo
	var sair := atual != "/" and not alvo.begins_with(atual + "/")
	if sair:
		caminho = atual
	else:
		while caminho != "/" and pai(caminho) != atual:
			caminho = pai(caminho)
	var porta: Vector2i = mapa.sala(caminho).porta
	if porta.x != ponto.x:
		return "←" if porta.x < ponto.x else "→"
	var norte := porta.y < RAIZ.position.y
	return "↑" if norte != sair else "↓"
