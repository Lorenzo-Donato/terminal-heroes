extends RefCounted

var falhas := 0


func conferir(certo: bool, mensagem: String) -> void:
	if not certo:
		falhas += 1
		printerr("FALHOU: ", mensagem)


func _tecla(codigo: Key, unicode: int = 0, ctrl := false, shift := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = codigo
	e.physical_keycode = codigo
	e.unicode = unicode
	e.ctrl_pressed = ctrl
	e.shift_pressed = shift
	return e
