class_name TerrenoEstacao
extends RefCounted
## A grade de jogo tem 32 px. A costa usa uma grade visual de 16 px com vértices compartilhados.

const CORRENTE := preload("res://scripts/mundo/corrente_mar.gdshader")


static func desenhar(mapa: Mapa, tiles: GerenciadorTiles, litoral := true) -> TileMapLayer:
	var terreno := TileMapLayer.new()
	terreno.name = "Terreno"
	terreno.tile_set = tiles.tileset
	terreno.z_index = -10
	for y in mapa.altura:
		for x in mapa.largura:
			var celula := Vector2i(x, y)
			var bioma := mapa.bioma(celula)
			var alto := mapa.e_alto(celula)
			var tipo := tiles.tipo(bioma, true)
			var mascara := 0
			if alto:
				mascara = GerenciadorTiles.mascara(func(dx: int, dy: int) -> bool:
					var vizinho := celula + Vector2i(dx, dy)
					return not mapa.dentro(vizinho) or (mapa.e_alto(vizinho) and tiles.tipo(mapa.bioma(vizinho), true) == tipo))
			terreno.set_cell(celula, tiles.fonte(bioma), tiles.peca(bioma, alto, mascara, celula))
	if litoral:
		terreno.add_child(_litoral(mapa, tiles))
	return terreno


static func _litoral(mapa: Mapa, tiles: GerenciadorTiles) -> TileMapLayer:
	var atlas: Dictionary = tiles.dados["tilesets"][GeradorMapa.MAR]["wang"]
	var fonte := TileSetAtlasSource.new()
	fonte.texture = load(GerenciadorTiles.PASTA + str(atlas["arquivo"]))
	fonte.texture_region_size = Vector2i.ONE * int(atlas["peca"])
	var ts := TileSet.new()
	ts.tile_size = fonte.texture_region_size
	ts.add_source(fonte, 0)
	for variantes in atlas["cantos"].values():
		for v in variantes:
			fonte.create_tile(Vector2i(v[0], v[1]))
	var camada := TileMapLayer.new()
	camada.name = "Litoral"
	camada.tile_set = ts
	var material := ShaderMaterial.new()
	material.shader = CORRENTE
	camada.material = material
	_pintar_litoral(camada, mapa, atlas["cantos"])
	return camada


static func _pintar_litoral(camada: TileMapLayer, mapa: Mapa, cantos: Dictionary) -> void:
	var dimensoes := Vector2i(mapa.largura, mapa.altura) * 2
	var passo := dimensoes.x + 1
	var vertices := PackedByteArray()
	vertices.resize(passo * (dimensoes.y + 1))
	for y in dimensoes.y + 1:
		for x in dimensoes.x + 1:
			vertices[y * passo + x] = int(vertice_mar(mapa, Vector2i(x, y)))
	for y in dimensoes.y:
		for x in dimensoes.x:
			var i := y * passo + x
			var mascara := vertices[i] | vertices[i + 1] << 1 | vertices[i + passo] << 2 | vertices[i + passo + 1] << 3
			if mascara == 0 and mapa.bioma(Vector2i(x >> 1, y >> 1)) != GeradorMapa.MAR:
				continue
			var variantes: Array = cantos[str(mascara)]
			var escolha: Array = variantes[(x * 11 + y * 7) % variantes.size()]
			camada.set_cell(Vector2i(x, y), 0, Vector2i(escolha[0], escolha[1]))


static func vertice_mar(mapa: Mapa, ponto: Vector2i) -> bool:
	var inicio := Vector2i((ponto.x - 1) >> 1, (ponto.y - 1) >> 1)
	var fim := Vector2i(ponto.x >> 1, ponto.y >> 1)
	var mar := 0
	var amostras := 0
	for y in range(inicio.y, fim.y + 1):
		for x in range(inicio.x, fim.x + 1):
			var c := Vector2i(x, y)
			amostras += 1
			if not mapa.dentro(c) or mapa.bioma(c) == GeradorMapa.MAR:
				mar += 1
	# O mesmo vértice decide a quina das quatro peças. O empate arredonda em direção à terra.
	return mar * 2 > amostras
