class_name InteriorPolar
extends Node2D
## Os dois atlas do PixelLab têm 8 × 8 peças de 16 px.
const MADEIRA := preload("res://assets/taberna.png")
const PEDRA := preload("res://assets/mina.png")
const BALCAO := preload("res://assets/tavern_counter.png")
const MESA := preload("res://assets/tavern_table.png")
const BANCADA := preload("res://assets/tavern_table_3.png")
const BARRIL := preload("res://assets/barrel.png")
const RESERVA := preload("res://assets/barrel_4.png")
const TAMANHO := Vector2i(704, 416)
var mina := false
var calor := false


func montar(pedra: bool) -> void:
	mina = pedra
	z_index = -8
	var fonte := TileSetAtlasSource.new()
	fonte.texture = PEDRA if mina else MADEIRA
	fonte.texture_region_size = Vector2i(16, 16)
	var piso := TileMapLayer.new()
	piso.tile_set = TileSet.new()
	piso.tile_set.tile_size = Vector2i(16, 16)
	piso.tile_set.add_source(fonte, 0)
	for y in 8:
		for x in 8:
			fonte.create_tile(Vector2i(x, y))
	for y in 26:
		for x in 44:
			var borda := x < 3 or x > 40 or y < 5 or y > 23
			var peca := Vector2i(3 + x % 2, 2 + y % 2)
			if borda:
				peca = Vector2i(1 + x % 2, 6 + y % 2)
			var variante := absi(hash(Vector2i(x, y))) % 4
			var espelho := TileSetAtlasSource.TRANSFORM_FLIP_H if variante % 2 else 0
			if variante > 1:
				espelho |= TileSetAtlasSource.TRANSFORM_FLIP_V
			piso.set_cell(Vector2i(x, y), 0, peca, espelho)
	piso.z_index = -1
	add_child(piso)
	_barreira(Rect2(0, 0, 704, 84))
	_barreira(Rect2(0, 384, 704, 32))
	_barreira(Rect2(0, 0, 48, 416))
	_barreira(Rect2(656, 0, 48, 416))
	for x in [84, 620]:
		_movel(BARRIL, Vector2(x, 102), 1.4)
		_movel(RESERVA, Vector2(x, 344), 1.3)
	for x in [160, 544]:
		_movel(BANCADA if mina else MESA, Vector2(x, 276), 2)
		if not mina:
			_movel(BALCAO, Vector2(x, 112), 2)


func _movel(textura: Texture2D, pes: Vector2, escala: float) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = textura
	sprite.scale = Vector2.ONE * escala
	sprite.position = pes - Vector2(0, 20 * escala)
	add_child(sprite)
	_barreira(Rect2(pes - Vector2(16 * escala, 14), Vector2(32 * escala, 16)))


func _barreira(area: Rect2) -> void:
	var parede := StaticBody2D.new()
	var colisao := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = area.size
	colisao.shape = forma
	parede.position = area.get_center()
	parede.add_child(colisao)
	add_child(parede)


func _draw() -> void:
	var luz := Color("#ffbe66") if calor or not mina else Color("#76abc6")
	draw_rect(Rect2(0, 0, 704, 80), Color("#071623ac"))
	draw_rect(Rect2(48, 80, 608, 304), Color("#130e1b66"))
	for x in [128, 320, 512]:
		draw_rect(Rect2(x - 5, 13, 74, 54), Color("#171b2a"))
		for i in 4:
			draw_rect(Rect2(x + 17 * (i % 2), 18 + 23 * (i / 2), 14, 19), luz)
	draw_rect(Rect2(300, 355, 104, 29), Color("#231a2e"))
	for i in 3:
		draw_rect(Rect2(304, 358 + 9 * i, 96, 4), Color("#997052"))
	for x in [160, 544]:
		draw_rect(Rect2(x - 42, 262, 84, 20), Color("#17142980"))
	if mina:
		for y in range(164, 352, 18):
			draw_rect(Rect2(286, y, 128, 6), Color("#36272b"))
		for x in [295, 401]:
			draw_line(Vector2(x, 354), Vector2(x, 147), Color("#122033"), 6)
			draw_line(Vector2(x, 354), Vector2(x, 147), luz, 2)
	else:
		draw_rect(Rect2(248, 144, 208, 176), Color("#713345"))
		draw_rect(Rect2(256, 152, 192, 160), luz, false, 2)
		for x in range(264, 450, 16):
			for y in [160, 304]:
				draw_rect(Rect2(x, y, 6, 3), luz)
		for raio in [16, 35, 54]:
			var pontos := PackedVector2Array()
			for eixo in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
				pontos.append(Vector2(352, 232) + eixo * raio)
			draw_polyline(pontos, Color("#cb8355"), 3)
