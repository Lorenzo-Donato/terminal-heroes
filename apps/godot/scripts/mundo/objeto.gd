class_name Objeto
extends StaticBody2D
## Um objeto do mapa (alarme, câmera, terminal, CRT, portão, painel, cofre), com o sprite do
## PixelLab apoiado pela base no pé da célula. Objetos de chão colidem só na base; portões
## colidem na célula inteira; objetos de parede não colidem e ficam no alto da parede. O tamanho
## de cada categoria já vem certo da importação (tools/sprites/importar_objetos.py, TAMANHOS). Um portão numa parede
## vertical usa a vista de lado..

const PASTA := "res://assets/objetos/"
const QUADRO := 48 # tamanho original dos quadros, se o manifesto não disser
const ALTURA_NA_PAREDE := 10.0 # quanto os objetos de parede sobem a partir do pé da célula

static var _manifesto := {}

var dados := {}
var sprite: Sprite2D


static func modelo(id: String) -> Dictionary:
	if _manifesto.is_empty():
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(PASTA + "objetos.json")) == OK:
			for o in json.data["objetos"]:
				_manifesto[o["id"]] = o
	return _manifesto.get(id, {})


static func criar(info: Dictionary) -> Objeto:
	var o := Objeto.new()
	o.dados = info
	var celula: Vector2i = info["celula"]
	o.position = Vector2(celula.x * GerenciadorTiles.PECA + GerenciadorTiles.PECA / 2.0, (celula.y + 1) * GerenciadorTiles.PECA)
	o.name = "%s_%d_%d" % [info["categoria"], celula.x, celula.y]
	return o


func _ready() -> void:
	var m := modelo(dados["id"])
	sprite = Sprite2D.new()
	var arquivo := str(m.get("arquivo", ""))
	var base := float(m.get("base", m.get("quadro", QUADRO)))
	if dados.get("vertical", false) and m.has("lado"):
		# Portão numa parede vertical: visto de lado, como a parede.
		arquivo = str(m["lado"]["arquivo"])
		base = float(m["lado"]["base"])
	sprite.texture = load(PASTA + arquivo)
	sprite.centered = false
	var quadro := float(m.get("quadro", QUADRO))
	var subir := ALTURA_NA_PAREDE if dados["lugar"] == "parede" else 0.0
	sprite.offset = Vector2(-quadro / 2.0, -base - subir)
	add_child(sprite)
	match dados["lugar"]:
		"chao":
			_colisao(Vector2(maxf(16.0, float(m.get("largura", 24)) - 12.0), 10), Vector2(0, -6))
		"porta":
			_colisao(Vector2(GerenciadorTiles.PECA, GerenciadorTiles.PECA), Vector2(0, -GerenciadorTiles.PECA / 2.0))


func _colisao(tamanho: Vector2, centro: Vector2) -> void:
	var forma := CollisionShape2D.new()
	var retangulo := RectangleShape2D.new()
	retangulo.size = tamanho
	forma.shape = retangulo
	forma.position = centro
	add_child(forma)
