class_name TraducoesMissao
extends RefCounted
## Localiza a apresentação sem alterar a identidade ou o resultado da validação.

const CAMPOS := {"objetivos": "objectives", "dicas": "hints"}


static func titulo(missao: String, padrao: String) -> String:
	var dados := _traducao(missao)
	var texto: Variant = dados.get("title")
	return texto if texto is String and not texto.strip_edges().is_empty() else padrao


static func aplicar(missao: String, contexto: Dictionary) -> Dictionary:
	var localizado := contexto.duplicate()
	var dados := _traducao(missao)
	if contexto.has("titulo"):
		localizado["titulo"] = titulo(missao, str(contexto["titulo"]))
	for campo in CAMPOS:
		var original: Variant = contexto.get(campo)
		var traduzido: Variant = dados.get(CAMPOS[campo])
		if original is Array and traduzido is Array and original.size() == traduzido.size():
			localizado[campo] = original.duplicate()
			for indice in original.size():
				var linha: Variant = traduzido[indice]
				if linha is String and not linha.strip_edges().is_empty():
					localizado[campo][indice] = linha
	return localizado


static func _traducao(missao: String) -> Dictionary:
	return CatalogoIdiomas.buscar(CatalogoIdiomas.idioma_ativo, "missoes", missao, {})
