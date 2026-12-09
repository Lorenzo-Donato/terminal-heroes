class_name GradeTerminal
extends RefCounted
## Leitura da grade em trechos (formato do labd): cada trecho tem coluna inicial "c" e texto "t".


## Texto de uma linha, com espaços onde não há trecho, sem espaços à direita.
static func texto_da_linha(trechos: Array) -> String:
	var texto := ""
	for trecho in trechos:
		var coluna := int(trecho.get("c", 0))
		var largura := int(trecho.get("l", 1))
		while _colunas(texto) < coluna:
			texto += " "
		var conteudo := str(trecho.get("t", ""))
		texto += conteudo
		if largura == 2:
			texto += "​".repeat(conteudo.length()) # marca a coluna extra do caractere largo
	return texto.replace("​", "").strip_edges(false, true)


static func _colunas(texto: String) -> int:
	return texto.length()
