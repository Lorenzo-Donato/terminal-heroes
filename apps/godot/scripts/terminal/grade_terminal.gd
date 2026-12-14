class_name GradeTerminal
extends RefCounted
## Leitura da grade em trechos (formato do labd): cada trecho tem coluna inicial "c" e texto "t".


## Aplica uma grade completa ou incremental ("alteradas") sobre a grade anterior.
static func aplicar(anterior: Dictionary, mensagem: Dictionary) -> Dictionary:
	if mensagem.has("conteudo") or not mensagem.has("alteradas"):
		return mensagem
	var linhas := maxi(0, int(mensagem.get("linhas", 0)))
	var conteudo: Array = anterior.get("conteudo", []).duplicate()
	if conteudo.size() > linhas:
		conteudo.resize(linhas)
	while conteudo.size() < linhas:
		conteudo.append([])
	for item in mensagem["alteradas"]:
		if item is Dictionary:
			var indice := int(item.get("i", -1))
			if indice >= 0 and indice < conteudo.size():
				conteudo[indice] = item.get("t", [])
	var resultado := mensagem.duplicate()
	resultado.erase("alteradas")
	resultado["conteudo"] = conteudo
	return resultado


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


## Uma String por coluna: o caractere, " " em branco e "" na segunda coluna de um caractere largo.
static func celulas_da_linha(trechos: Array, colunas: int) -> PackedStringArray:
	var celulas := PackedStringArray()
	celulas.resize(colunas)
	celulas.fill(" ")
	for trecho in trechos:
		var coluna := int(trecho.get("c", 0))
		var largura := int(trecho.get("l", 1))
		var conteudo := str(trecho.get("t", ""))
		for i in conteudo.length():
			if coluna >= colunas:
				break
			celulas[coluna] = conteudo[i]
			if largura == 2 and coluna + 1 < colunas:
				celulas[coluna + 1] = ""
			coluna += largura
	return celulas


## Primeira linha do histórico que a grade mostra (0 sem histórico).
static func deslocamento(grade: Dictionary) -> int:
	var rolagem = grade.get("rolagem", {})
	return int(rolagem.get("deslocamento", 0)) if rolagem is Dictionary else 0


## true quando a grade mostra o fim do histórico, onde o programa escreve.
static func no_fim(grade: Dictionary) -> bool:
	var rolagem = grade.get("rolagem", {})
	if not rolagem is Dictionary or rolagem.is_empty():
		return true
	return int(rolagem["deslocamento"]) + int(rolagem["visivel"]) >= int(rolagem["total"])


## Põe duas posições (coluna, linha no histórico) em ordem de leitura.
static func ordenar(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	if b.y < a.y or (b.y == a.y and b.x < a.x):
		return [b, a]
	return [a, b]


## Texto entre duas posições (coluna, linha no histórico), incluindo as duas pontas, com cada
## linha sem espaços à direita. Só entram as linhas que a grade mostra agora.
static func texto_selecionado(grade: Dictionary, a: Vector2i, b: Vector2i) -> String:
	var pontas := ordenar(a, b)
	var colunas := int(grade.get("colunas", 0))
	var conteudo: Array = grade.get("conteudo", [])
	var topo := deslocamento(grade)
	var linhas := PackedStringArray()
	for absoluta in range(maxi(pontas[0].y, topo), mini(pontas[1].y, topo + conteudo.size() - 1) + 1):
		var celulas := celulas_da_linha(conteudo[absoluta - topo], colunas)
		var de := pontas[0].x if absoluta == pontas[0].y else 0
		var ate := pontas[1].x if absoluta == pontas[1].y else colunas - 1
		linhas.append("".join(celulas.slice(de, ate + 1)).strip_edges(false, true))
	return "\n".join(linhas)


## true quando a tela selecionada inteira está na grade (dá para copiar sem pedir ao labd).
static func selecao_visivel(grade: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	var topo := deslocamento(grade)
	var visiveis: int = grade.get("conteudo", []).size()
	return mini(a.y, b.y) >= topo and maxi(a.y, b.y) < topo + visiveis


## Texto entre duas posições a partir das linhas que o labd mandou num "trecho" (a primeira é a
## linha `de` do histórico). As pontas são cortadas por caractere: exato no ASCII, aproximado
## numa linha com caracteres largos antes do corte.
static func texto_do_trecho(linhas: Array, de: int, a: Vector2i, b: Vector2i) -> String:
	var pontas := ordenar(a, b)
	var saida := PackedStringArray()
	for i in linhas.size():
		var absoluta := de + i
		if absoluta < pontas[0].y or absoluta > pontas[1].y:
			continue
		var texto := str(linhas[i])
		var inicio := pontas[0].x if absoluta == pontas[0].y else 0
		var fim := pontas[1].x + 1 if absoluta == pontas[1].y else texto.length()
		saida.append(texto.substr(inicio, maxi(0, fim - inicio)).strip_edges(false, true))
	return "\n".join(saida)


## Colunas da palavra (sem espaços) sob a coluna dada, para o clique duplo. Vector2i(de, ate);
## numa célula em branco devolve só ela.
static func palavra(trechos: Array, colunas: int, coluna: int) -> Vector2i:
	var celulas := celulas_da_linha(trechos, colunas)
	if coluna < 0 or coluna >= colunas or celulas[coluna] == " ":
		return Vector2i(coluna, coluna)
	var de := coluna
	while de > 0 and celulas[de - 1] != " ":
		de -= 1
	var ate := coluna
	while ate + 1 < colunas and celulas[ate + 1] != " ":
		ate += 1
	return Vector2i(de, ate)
