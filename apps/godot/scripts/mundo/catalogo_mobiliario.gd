class_name CatalogoMobiliario
extends RefCounted
## Catálogo declarativo de mobiliário e placas físicas: textura, escala, âncora e colisão.

const PECAS := {
	"barril": {"textura": "res://assets/barrel.png", "escala": 1.0, "colisao": Vector2(28, 14), "deslocamento_y": -20.0},
	"reserva": {"textura": "res://assets/barrel_4.png", "escala": 1.0, "colisao": Vector2(28, 14), "deslocamento_y": -20.0},
	"mesa": {"textura": "res://assets/tavern_table.png", "escala": 1.0, "colisao": Vector2(34, 16), "deslocamento_y": -20.0},
	"bancada": {"textura": "res://assets/tavern_table_3.png", "escala": 1.0, "colisao": Vector2(34, 16), "deslocamento_y": -20.0},
	"balcao": {"textura": "res://assets/tavern_counter.png", "escala": 1.5, "colisao": Vector2(48, 18), "deslocamento_y": -30.0},
}

const INTERIORES := {
	"taberna": [
		{"peca": "barril", "pes": Vector2(84, 102)},
		{"peca": "reserva", "pes": Vector2(84, 344)},
		{"peca": "barril", "pes": Vector2(620, 102)},
		{"peca": "reserva", "pes": Vector2(620, 344)},
		{"peca": "mesa", "pes": Vector2(160, 276)},
		{"peca": "mesa", "pes": Vector2(544, 276)},
		{"peca": "balcao", "pes": Vector2(160, 112), "destaque": true},
		{"peca": "balcao", "pes": Vector2(544, 112)},
	],
	"mina": [
		{"peca": "barril", "pes": Vector2(84, 102)},
		{"peca": "reserva", "pes": Vector2(84, 344)},
		{"peca": "barril", "pes": Vector2(620, 102)},
		{"peca": "reserva", "pes": Vector2(620, 344)},
		{"peca": "bancada", "pes": Vector2(160, 276)},
		{"peca": "bancada", "pes": Vector2(544, 276), "destaque": true},
	],
}

const ENTRADAS_BASE := [
	{"id": "trilha-taberna", "deslocamento": Vector2i(-3, 0), "dica": "rota.trilha_taberna", "rotulo": "mina.taberna"},
	{"id": "entrada-atlas", "deslocamento": Vector2i(3, 0), "dica": "rota.entrada_atlas", "rotulo": "atlas.nome"},
	{"id": "doca-sinais", "deslocamento": Vector2i(-5, 0), "dica": "rota.doca_sinais", "rotulo": "rota.norte"},
]


static func layout(ambiente: String) -> Array:
	return INTERIORES.get(ambiente, [])


static func criar(peca: String, pes: Vector2) -> Objeto:
	var spec: Dictionary = PECAS.get(peca, {})
	if spec.is_empty():
		return null
	var textura: Texture2D = load(str(spec["textura"]))
	var escala := float(spec.get("escala", 1.0))
	var colisao: Vector2 = spec.get("colisao", Vector2(32.0 * escala, 16.0))
	var deslocamento_y := float(spec.get("deslocamento_y", -20.0 * escala))
	return Objeto.criar_movel(textura, pes, escala, colisao, deslocamento_y)
