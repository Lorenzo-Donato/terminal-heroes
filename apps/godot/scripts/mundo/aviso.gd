class_name Aviso
extends Label
## O retorno imediato do que o jogador conquista no terminal: um aviso a cada objetivo cumprido e
## uma comemoração maior quando a missão acaba. Os avisos entram numa fila e aparecem um de cada
## vez, com um pulo e um brilho de fósforo, para nenhum se perder atrás do outro.

const DURACAO := 2.2
const DURACAO_DESTAQUE := 4.0
const FONTE := 13
const FONTE_DESTAQUE := 18

var _fila: Array[Dictionary] = []
var _restante := 0.0


## Os objetivos que passaram de pendentes a cumpridos entre uma validação e a seguinte.
static func novos_cumpridos(antes: Array, depois: Array) -> Array[int]:
	var novos: Array[int] = []
	for i in depois.size():
		var era: bool = i < antes.size() and antes[i]
		if depois[i] and not era:
			novos.append(i)
	return novos


func _ready() -> void:
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_theme_constant_override("outline_size", 4)
	add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.03, 0.9))
	hide()


## Põe um aviso na fila; `destaque` é para o fim da missão.
func avisar(texto: String, destaque := false) -> void:
	_fila.append({"texto": texto, "destaque": destaque})
	if _restante <= 0.0:
		_proximo()


func limpar() -> void:
	_fila.clear()
	_proximo()


func ocupado() -> bool:
	return _restante > 0.0 or not _fila.is_empty()


func _process(delta: float) -> void:
	if _restante <= 0.0:
		return
	_restante -= delta
	if _restante <= 0.0:
		_proximo()


func _proximo() -> void:
	if _fila.is_empty():
		_restante = 0.0
		hide()
		return
	var aviso: Dictionary = _fila.pop_front()
	var destaque: bool = aviso["destaque"]
	text = aviso["texto"]
	add_theme_font_size_override("font_size", FONTE_DESTAQUE if destaque else FONTE)
	_restante = DURACAO_DESTAQUE if destaque else DURACAO
	show()
	_animar(destaque)


func _animar(destaque: bool) -> void:
	pivot_offset = size / 2.0
	scale = Vector2.ONE * (1.4 if destaque else 1.2)
	modulate = Color(2.0, 2.0, 2.0, 0.0)
	var t := create_tween().set_parallel()
	t.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "modulate", Color.WHITE, 0.35)
