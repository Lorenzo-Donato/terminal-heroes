class_name TraducoesMissao
extends RefCounted
## Traduz só o texto exibido. O manifesto e o labd continuam decidindo os objetivos e a validação.

const CAMINHO := "res://i18n/en.json"
static var _ingles: Dictionary = {}


static func aplicar(missao: String, contexto: Dictionary) -> Dictionary:
	if Configuracoes.idioma_ativo != "en":
		return contexto
	if _ingles.is_empty():
		var arquivo := FileAccess.open(CAMINHO, FileAccess.READ)
		if arquivo == null:
			push_warning("traduções de missão indisponíveis: " + CAMINHO)
			return contexto
		var dados: Variant = JSON.parse_string(arquivo.get_as_text())
		if not dados is Dictionary:
			push_warning("traduções de missão inválidas: " + CAMINHO)
			return contexto
		_ingles = dados
	var traducao: Variant = _ingles.get(missao)
	if not traducao is Dictionary:
		return contexto
	var objetivos: Variant = contexto.get("objetivos", [])
	var dicas: Variant = contexto.get("dicas", [])
	if not objetivos is Array or not dicas is Array:
		return contexto
	if traducao.get("objectives", []).size() != objetivos.size() or traducao.get("hints", []).size() != dicas.size():
		push_warning("tradução desatualizada da missão: " + missao)
		return contexto
	var localizado := contexto.duplicate()
	localizado["titulo"] = traducao["title"]
	localizado["objetivos"] = traducao["objectives"].duplicate()
	localizado["dicas"] = traducao["hints"].duplicate()
	return localizado
