class_name Crt
extends StaticBody2D
## O terminal CRT da estação: mesa, monitor bege e um cursor de fósforo piscando. A origem é o
## pé da mesa, para ordenar por Y com os pinguins; só a base da mesa colide.

const COR_MESA := Color("#5a4632")
const COR_CRT := Color("#c9c2a8")
const COR_TELA := Color("#0c1612")
const COR_FOSFORO := Color("#85c78a")

var _tempo := 0.0


func _ready() -> void:
	var forma := CollisionShape2D.new()
	var retangulo := RectangleShape2D.new()
	retangulo.size = Vector2(48, 12)
	forma.shape = retangulo
	forma.position = Vector2(0, -6)
	add_child(forma)


func _process(delta: float) -> void:
	var antes := fmod(_tempo, 1.0) < 0.5
	_tempo += delta
	if (fmod(_tempo, 1.0) < 0.5) != antes:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-26, -18, 52, 14), COR_MESA)
	draw_rect(Rect2(-26, -4, 4, 6), COR_MESA.darkened(0.3))
	draw_rect(Rect2(22, -4, 4, 6), COR_MESA.darkened(0.3))
	draw_rect(Rect2(-16, -46, 32, 30), COR_CRT)
	draw_rect(Rect2(-12, -42, 24, 18), COR_TELA)
	draw_rect(Rect2(-10, -39, 10, 2), COR_FOSFORO)
	if fmod(_tempo, 1.0) < 0.5:
		draw_rect(Rect2(1, -39, 3, 2), COR_FOSFORO)
