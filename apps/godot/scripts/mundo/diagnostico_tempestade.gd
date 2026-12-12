class_name DiagnosticoTempestade
extends RefCounted
## Combina os resultados dos objetivos com sondas feitas pela conta do jogador.

const MISSAO := "before-the-storm"
const MAPAS_ORIGINAIS := ["original-ilha", "original-norte", "original-farol"]


static func explicar(estado: Dictionary) -> Dictionary:
	var sondas: Variant = estado.get("sondas")
	var cumpridos: Array = estado["objetivos"]
	if not sondas is Dictionary or sondas.is_empty() or cumpridos.size() != 4:
		return {}
	var observados: Array = estado.get("observados", [])
	var causas := {}
	for i in cumpridos.size():
		if cumpridos[i] or (not observados.is_empty() and not observados[i]):
			continue
		match i:
			0: causas[i] = [_mapas(sondas)]
			1: causas[i] = [_diario(sondas)]
			2: causas[i] = [_caminho(sondas)]
			3: causas[i] = _originais(sondas, cumpridos)
	return causas


static func _mapas(sondas: Dictionary) -> String:
	if sondas.get("backup-mapas") == false:
		return "diagnostico_mapas_ausentes"
	if sondas.get("backup-mapas") == true:
		if sondas.get("backup-farol") == false:
			return "diagnostico_farol_ausente"
		return "diagnostico_mapas_divergentes"
	return ""


static func _diario(sondas: Dictionary) -> String:
	if sondas.get("backup-diario") == false:
		return "diagnostico_diario_ausente"
	if sondas.get("backup-diario-legivel") == false and sondas.get("backup-diario") == true:
		return "diagnostico_diario_ilegivel"
	return "diagnostico_diario_divergente" if sondas.get("backup-diario-legivel") == true else ""


static func _caminho(sondas: Dictionary) -> String:
	if sondas.get("caminho") == false:
		return "diagnostico_caminho_ausente"
	if sondas.get("caminho-legivel") == false and sondas.get("caminho") == true:
		return "diagnostico_caminho_ilegivel"
	if sondas.get("caminho-na-copia") == true:
		return "diagnostico_caminho_copia"
	if sondas.get("caminho-relativo") == true:
		return "diagnostico_caminho_relativo"
	return "diagnostico_caminho_divergente" if sondas.get("caminho-legivel") == true else ""


static func _originais(sondas: Dictionary, cumpridos: Array) -> PackedStringArray:
	var chaves := PackedStringArray()
	if MAPAS_ORIGINAIS.any(func(id: String) -> bool: return sondas.get(id) == false):
		chaves.append("diagnostico_originais_mapas_recuperar" if cumpridos[0] else "diagnostico_originais_mapas_ausentes")
	if sondas.get("original-diario") == false:
		chaves.append("diagnostico_original_diario_recuperar" if cumpridos[1] else "diagnostico_original_diario_ausente")
	if chaves.is_empty() and sondas.get("original-diario") == true:
		if MAPAS_ORIGINAIS.all(func(id: String) -> bool: return sondas.get(id) == true):
			chaves.append("diagnostico_originais_divergentes")
	return chaves
