class_name CatalogoIdiomas
extends RefCounted
## Catálogos distribuídos com o jogo. O manifesto continua sendo a fonte do estado Linux.

const PASTA := "res://i18n/"
const PADRAO := "pt"

static var idioma_ativo := PADRAO
static var _catalogos: Dictionary = {}
static var _idiomas: Dictionary = {}


static func idiomas() -> Dictionary:
	if _idiomas.is_empty():
		_idiomas = _ler("idiomas")
		_idiomas[PADRAO] = "Português"
	return _idiomas.duplicate()


static func proximo(atual: String) -> String:
	var codigos := idiomas().keys()
	return codigos[(codigos.find(atual) + 1) % codigos.size()]


static func buscar(idioma: String, grupo: String, chave: String, padrao: Variant) -> Variant:
	if not idiomas().has(idioma):
		return padrao
	if not _catalogos.has(idioma):
		_catalogos[idioma] = _ler(idioma)
	var caixa: Variant = _catalogos[idioma].get(grupo)
	if not caixa is Dictionary:
		return padrao
	var valor: Variant = caixa.get(chave)
	return valor if typeof(valor) == typeof(padrao) else padrao


static func texto(idioma: String, grupo: String, chave: String, padrao: String) -> String:
	var valor: String = buscar(idioma, grupo, chave, padrao)
	return padrao if valor.strip_edges().is_empty() else valor


static func localizar(padrao: String, grupo := "interface", chave := "") -> String:
	var id := padrao if chave.is_empty() else chave
	var fonte := texto(PADRAO, grupo, id, padrao)
	return texto(idioma_ativo, grupo, id, fonte)


static func _ler(nome: String) -> Dictionary:
	var caminho := PASTA + nome + ".json"
	if not FileAccess.file_exists(caminho):
		return {}
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if not dados is Dictionary:
		push_warning("Catálogo inválido: " + caminho)
		return {}
	return dados
