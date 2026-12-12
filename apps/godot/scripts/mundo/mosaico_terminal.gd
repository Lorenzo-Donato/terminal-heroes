class_name MosaicoTerminal
extends RefCounted
## Divide a área em painéis exclusivos. Janelas estreitas empilham as duas áreas.

const MARGEM := 5.0
const ESPACO := 6.0
const RODAPE := 13.0
const LARGURA_LADO_A_LADO := 560.0


static func dividir(area: Vector2, com_painel: bool, com_rodape: bool) -> Dictionary:
	var corpo := Rect2(Vector2.ONE * MARGEM, area - Vector2.ONE * MARGEM * 2.0)
	var rodape := Rect2(Vector2(corpo.position.x, corpo.end.y - RODAPE), Vector2(corpo.size.x, RODAPE))
	if com_rodape:
		corpo.size.y -= RODAPE + ESPACO
	var grade := corpo
	var painel := Rect2()
	if com_painel and area.x >= LARGURA_LADO_A_LADO:
		var largura := roundf(clampf(corpo.size.x * 0.33, 190.0, 280.0))
		grade.size.x -= largura + ESPACO
		painel = Rect2(Vector2(grade.end.x + ESPACO, corpo.position.y), Vector2(largura, corpo.size.y))
	elif com_painel:
		grade.size.y = floorf((corpo.size.y - ESPACO) * 0.46)
		var topo := grade.end.y + ESPACO
		painel = Rect2(Vector2(corpo.position.x, topo), Vector2(corpo.size.x, corpo.end.y - topo))
	return {"grade": grade, "painel": painel, "rodape": rodape}
