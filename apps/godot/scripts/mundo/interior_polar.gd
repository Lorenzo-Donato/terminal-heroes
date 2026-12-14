class_name InteriorPolar
extends Node2D
const BALCAO := preload("res://assets/tavern_counter.png")
const MESA := preload("res://assets/tavern_table.png")
const BANCADA := preload("res://assets/tavern_table_3.png")
const BARRIL := preload("res://assets/barrel.png")
const RESERVA := preload("res://assets/barrel_4.png")
const TAMANHO := Vector2i(704, 416)
const TEMPERATURA_INCERTA := 0
const TEMPERATURA_FRIA := -1
const TEMPERATURA_QUENTE := 1
var mina := false
var calor := false
var temperatura := TEMPERATURA_INCERTA
var chaleira := false
var moveis: Array[Objeto] = []
var destaque: Objeto
var _chao := Node2D.new()


func definir_conforto(nova_temperatura: int, com_chaleira: bool) -> bool:
	var mudou := temperatura != nova_temperatura or chaleira != com_chaleira
	temperatura = nova_temperatura
	calor = temperatura == TEMPERATURA_QUENTE
	chaleira = com_chaleira
	if mudou:
		_chao.queue_redraw()
	return mudou


func montar(pedra: bool) -> void:
	mina = pedra
	y_sort_enabled = true
	var tiles := GerenciadorTiles.carregar()
	var mapa := planta(mina)
	var piso := TerrenoEstacao.desenhar(mapa, tiles, false)
	piso.z_index = -9
	add_child(piso)
	_chao.z_index = -8
	_chao.draw.connect(_desenhar_chao)
	add_child(_chao)
	for x in [84, 620]:
		_movel(BARRIL, Vector2(x, 102), 1.0)
		_movel(RESERVA, Vector2(x, 344), 1.0)
	for x in [160, 544]:
		var mesa := _movel(BANCADA if mina else MESA, Vector2(x, 276), 1.0)
		if mina and x == 544:
			destaque = mesa
		if not mina:
			var balcao := _movel(BALCAO, Vector2(x, 112), 1.5)
			if x == 160:
				destaque = balcao


static func planta(pedra: bool) -> Mapa:
	var material := "mina" if pedra else "taberna"
	var tamanho := TAMANHO / GerenciadorTiles.PECA
	var mapa := Mapa.new(tamanho.x, tamanho.y, material)
	for y in range(2, tamanho.y - 1):
		for x in range(1, tamanho.x - 1):
			var lateral := mini(x, tamanho.x - 1 - x)
			var canto := lateral == 1 and y in [2, 11]
			var pilar := pedra and lateral <= 2 and y in [5, 9]
			mapa.definir(Vector2i(x, y), material, canto or pilar)
	return mapa


func _movel(textura: Texture2D, pes: Vector2, escala: float) -> Objeto:
	var item := Objeto.criar_movel(textura, pes, escala)
	add_child(item)
	moveis.append(item)
	return item


func _cor_luz() -> Color:
	if not mina or temperatura == TEMPERATURA_QUENTE:
		return Color("#ffbe66")
	return Color("#68a2c4") if temperatura == TEMPERATURA_FRIA else Color("#95a3b0")


func _desenhar_chao() -> void:
	var luz := _cor_luz()
	_chao.draw_rect(Rect2(0, 0, 704, 80), Color("#071623ac"))
	_chao.draw_rect(Rect2(32, 64, 640, 320), Color("#130e1b66"))
	for x in [128, 320, 512]:
		_chao.draw_rect(Rect2(x - 5, 13, 74, 54), Color("#171b2a"))
		for i in 4:
			_chao.draw_rect(Rect2(x + 17 * (i % 2), 18 + 23 * (i / 2), 14, 19), luz)
	_chao.draw_rect(Rect2(300, 355, 104, 29), Color("#231a2e"))
	for i in 3:
		_chao.draw_rect(Rect2(304, 358 + 9 * i, 96, 4), Color("#997052"))
	for x in [160, 544]:
		_chao.draw_rect(Rect2(x - 20, 269, 40, 10), Color("#17142980"))
	if mina:
		_desenhar_mina(luz)
	else:
		_desenhar_taberna(luz)


func _desenhar_mina(luz: Color) -> void:
	if temperatura == TEMPERATURA_QUENTE:
		_chao.draw_rect(Rect2(246, 152, 212, 168), Color("#ffbe6622"))
		_chao.draw_rect(Rect2(276, 172, 152, 118), Color("#ffbe6626"))
	elif temperatura == TEMPERATURA_FRIA:
		_chao.draw_rect(Rect2(246, 152, 212, 168), Color("#5fa8d324"))
	for y in range(164, 352, 18):
		_chao.draw_rect(Rect2(286, y, 128, 6), Color("#36272b"))
	for x in [295, 401]:
		_chao.draw_line(Vector2(x, 354), Vector2(x, 147), Color("#122033"), 6)
		_chao.draw_line(Vector2(x, 354), Vector2(x, 147), luz, 2)
	_chao.draw_rect(Rect2(332, 154, 40, 10), Color("#1d2330"))
	_chao.draw_rect(Rect2(336, 157, 32, 4), luz)
	if chaleira:
		_chao.draw_rect(Rect2(232, 186, 20, 12), Color("#3d2b2e"))
		_chao.draw_rect(Rect2(236, 182, 12, 10), Color("#4f8db5"))
		_chao.draw_rect(Rect2(248, 184, 4, 5), Color("#4f8db5"))
		_chao.draw_rect(Rect2(238, 180, 8, 2), Color("#d7e8f5"))
		_chao.draw_line(Vector2(240, 178), Vector2(238, 172), Color("#f6e7cbcc"), 2)
		_chao.draw_line(Vector2(244, 178), Vector2(246, 171), Color("#f6e7cbcc"), 2)


func _desenhar_taberna(luz: Color) -> void:
	_chao.draw_rect(Rect2(248, 144, 208, 176), Color("#713345"))
	_chao.draw_rect(Rect2(256, 152, 192, 160), luz, false, 2)
	for x in range(264, 450, 16):
		for y in [160, 304]:
			_chao.draw_rect(Rect2(x, y, 6, 3), luz)
	for raio in [16, 35, 54]:
		var pontos := PackedVector2Array()
		for eixo in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
			pontos.append(Vector2(352, 232) + eixo * raio)
		_chao.draw_polyline(pontos, Color("#cb8355"), 3)
