class_name ColecaoHandbook
extends RefCounted
## O save guarda IDs estáveis. O currículo associa esses IDs aos objetivos dos manifestos.

static var _trilhas: Dictionary


static func trilha(missao: String) -> Array:
	if _trilhas.is_empty():
		var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/curriculo.json"))
		if dados is Dictionary:
			_trilhas = dados
	return _trilhas.get(missao, [])


static func incluir(destino: Array[String], missao: String, etapas: Array) -> void:
	var roteiro := trilha(missao)
	for i in etapas:
		if i < 0 or i >= roteiro.size():
			continue
		for id: String in roteiro[i]:
			if not destino.has(id):
				destino.append(id)


static func incluir_missao(destino: Array[String], missao: String) -> void:
	incluir(destino, missao, range(trilha(missao).size()))


static func leitura(descobertas: Array[String]) -> String:
	var entradas := PackedStringArray()
	for id in descobertas:
		var base: Array = CatalogoIdiomas.buscar("pt", "handbook", id, [])
		var ficha: Array = CatalogoIdiomas.buscar(CatalogoIdiomas.idioma_ativo, "handbook", id, base)
		if ficha.size() == 4:
			entradas.append("%s\n%s" % [ficha[0], CatalogoIdiomas.localizar("Sintaxe: %s\nExemplo: %s\n%s") % [ficha[1], ficha[2], ficha[3]]])
	if entradas.is_empty():
		return CatalogoIdiomas.localizar("Cumpra um objetivo da campanha ou de Primeiros Passos para descobrir seu primeiro conceito.")
	return "\n\n".join(entradas)
