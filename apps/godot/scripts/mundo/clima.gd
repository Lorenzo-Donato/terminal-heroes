class_name Clima
extends CanvasLayer
## O tempo lá fora: limpo ou tempestade (neve caindo de lado e a luz mais fria). Fica por cima do
## mapa e por baixo da interface. Quem decide o clima são os eventos das missões (EventosMissao).

const TEMPESTADE := "tempestade"
const LIMPO := "limpo"
const TINTA := Color(0.18, 0.24, 0.42, 0.38) # a luz cai: a neve branca aparece mesmo sobre o gelo

var atual := LIMPO
var _neve: CPUParticles2D
var _tinta: ColorRect


func _ready() -> void:
	layer = 2
	_tinta = ColorRect.new()
	_tinta.color = Color(TINTA, 0.0)
	_tinta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tinta)
	_neve = CPUParticles2D.new()
	_neve.emitting = false
	_neve.amount = 360
	_neve.lifetime = 2.4
	_neve.preprocess = 2.4
	_neve.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_neve.direction = Vector2(-0.45, 1)
	_neve.spread = 8.0
	_neve.gravity = Vector2.ZERO
	_neve.initial_velocity_min = 110.0
	_neve.initial_velocity_max = 170.0
	_neve.scale_amount_min = 1.5
	_neve.scale_amount_max = 3.0
	_neve.color = Color(1, 1, 1, 0.9)
	add_child(_neve)
	ajustar(Vector2(640, 360))


## Cobre a tela inteira, com a neve nascendo um pouco acima e à direita para entrar na diagonal.
func ajustar(tela: Vector2) -> void:
	_tinta.size = tela
	_neve.position = Vector2(tela.x * 0.6, -20)
	_neve.emission_rect_extents = Vector2(tela.x * 0.7, 10)


func definir(clima: String, animado := true) -> void:
	atual = clima
	var tempestade := clima == TEMPESTADE
	_neve.emitting = tempestade
	var cor := Color(TINTA, TINTA.a if tempestade else 0.0)
	if animado:
		create_tween().tween_property(_tinta, "color", cor, 1.5)
	else:
		_tinta.color = cor
