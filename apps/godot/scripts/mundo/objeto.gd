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
## Portão: aberto deixa passar. Painel: a luz de status (vermelha trancado, verde liberado).
var aberto := false
var luz: ColorRect
var _forma: CollisionShape2D
var _abrindo: Tween

const LUZ_TRANCADO := Color("#e0453a")
const LUZ_LIBERADO := Color("#4fd36b")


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


## Mobília avulsa (taberna, mina): âncora nos pés, colisão padronizada na base e ordenação por Y.
static func criar_movel(textura: Texture2D, pes: Vector2, escala := 1.0,
		colisao := Vector2.ZERO, deslocamento_y := 0.0) -> Objeto:
	var o := Objeto.new()
	o.position = pes
	o.sprite = Sprite2D.new()
	o.sprite.texture = textura
	o.sprite.scale = Vector2.ONE * escala
	o.sprite.position = Vector2(0, deslocamento_y if deslocamento_y != 0.0 else -20.0 * escala)
	o.add_child(o.sprite)
	var caixa := colisao if colisao != Vector2.ZERO else Vector2(32.0 * escala, 16.0)
	o._colisao(caixa, Vector2(0, -6.0))
	return o


func _ready() -> void:
	if dados.is_empty():
		return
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
	if dados["categoria"] == "painel":
		indicar(LUZ_TRANCADO)


## Indicador de um equipamento, acima do sprite.
func indicar(cor: Color) -> void:
	if luz == null:
		luz = ColorRect.new()
		luz.size = Vector2(4, 4)
		var topo := sprite.offset.y if not dados.is_empty() else sprite.position.y - 16.0 * sprite.scale.y
		luz.position = Vector2(-2, topo - 6)
		luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(luz)
	luz.color = cor


## Portão: abre (com a animação do PixelLab quando visto de frente) e deixa passar. Painel: luz verde.
func abrir(animado := true) -> void:
	aberto = true
	if luz != null:
		luz.color = LUZ_LIBERADO
	if _forma != null:
		_forma.set_deferred("disabled", true)
	if dados["lugar"] != "porta":
		return
	var m := modelo(dados["id"])
	var quadros := int(m.get("abrir", {}).get("quadros", 0))
	if quadros > 0 and not dados.get("vertical", false):
		sprite.texture = load(PASTA + str(m["abrir"]["arquivo"]))
		sprite.hframes = quadros
		sprite.frame = 0 if animado else quadros - 1
		if animado:
			_abrindo = create_tween()
			_abrindo.tween_property(sprite, "frame", quadros - 1, 0.9)
	else:
		# De lado não há animação: o portão recolhe para dentro da parede.
		sprite.modulate.a = 1.0 if animado else 0.0
		if animado:
			_abrindo = create_tween()
			_abrindo.tween_property(sprite, "modulate:a", 0.0, 0.6)


## Volta ao estado trancado (reiniciar a missão).
func fechar() -> void:
	aberto = false
	if _abrindo != null:
		_abrindo.kill()
	if luz != null:
		luz.color = LUZ_TRANCADO
	if _forma != null:
		_forma.set_deferred("disabled", false)
	if dados["lugar"] == "porta":
		var m := modelo(dados["id"])
		var vertical: bool = dados.get("vertical", false) and m.has("lado")
		sprite.texture = load(PASTA + str(m["lado"]["arquivo"] if vertical else m.get("arquivo", "")))
		sprite.hframes = 1
		sprite.frame = 0
		sprite.modulate.a = 1.0


func _colisao(tamanho: Vector2, centro: Vector2) -> void:
	var forma := CollisionShape2D.new()
	_forma = forma
	var retangulo := RectangleShape2D.new()
	retangulo.size = tamanho
	forma.shape = retangulo
	forma.position = centro
	add_child(forma)
