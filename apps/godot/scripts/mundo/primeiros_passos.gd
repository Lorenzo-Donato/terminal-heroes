class_name PrimeirosPassos
extends RefCounted

const MISSAO := "first-boot"
const ARQUIVOS := ["sinal.txt", "pasta.txt", "lista.txt", "recado.txt", "recuperado.txt"]
const CONCEITOS := [
	["entrada", "saida"], ["caminhos"], ["lista"], ["leitura"], ["erros"],
]


static func erro_save() -> String:
	return Configuracoes.localizar("Não foi possível gravar o progresso de The First Boot.")


static func dica(etapa: int, nivel: int) -> String:
	var etapas: Array = CatalogoIdiomas.buscar(Configuracoes.idioma_ativo, "pedagogia", MISSAO, {}).get("dicas", [])
	if etapa < 0 or etapa >= etapas.size():
		return ""
	return str(etapas[etapa][clampi(nivel, 0, etapas[etapa].size() - 1)])


static func handbook(etapas: Array[int]) -> String:
	var entradas := PackedStringArray()
	for etapa in CONCEITOS.size():
		if not etapas.has(etapa):
			continue
		for conceito in CONCEITOS[etapa]:
			var ficha: Array = CatalogoIdiomas.buscar(Configuracoes.idioma_ativo, "handbook", conceito, [])
			if ficha.size() == 4:
				entradas.append("%s\n%s" % [ficha[0], Configuracoes.localizar("Sintaxe: %s\nExemplo: %s\n%s") % [ficha[1], ficha[2], ficha[3]]])
	if entradas.is_empty():
		return Configuracoes.localizar("Conclua uma etapa de The First Boot para descobrir seu primeiro conceito.")
	return "\n\n".join(entradas)


static func diagnostico(etapa: int, sondas: Dictionary) -> String:
	var id := str(etapa)
	var nome: String = ARQUIVOS[etapa]
	if etapa == 4 and sondas.get("recuperado") == true:
		id = "motivo"
		nome = "motivo.txt"
	return _conferir_arquivo(nome, sondas.get("arquivo-" + id), sondas.get("leitura-" + id),
		sondas.get("pasta-" + id))


static func _conferir_arquivo(nome: String, existe: Variant, legivel: Variant, em_treino: Variant) -> String:
	if existe == false:
		if em_treino == true:
			return Configuracoes.localizar("%s está em ~/treino. A entrega pede o arquivo diretamente em ~/.") % nome
		return Configuracoes.localizar("%s ainda não foi encontrado em ~/. Confira o nome e o destino.") % nome
	if existe == true and legivel == false:
		return Configuracoes.localizar("%s existe, mas o usuário penguin não consegue lê-lo. Confira as permissões.") % nome
	if legivel == true:
		return Configuracoes.localizar("%s foi encontrado. Confira se o conteúdo corresponde ao enunciado.") % nome
	return Configuracoes.localizar("Laboratório ainda não confirmou esta etapa.")
