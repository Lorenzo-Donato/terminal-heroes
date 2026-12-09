class_name Progresso
extends RefCounted
## O progresso salvo (M5): as missões concluídas, num JSON em user://. O labd confere o estado de
## verdade; isto só lembra o que já foi conquistado entre uma partida e outra.

const ARQUIVO_PADRAO := "user://progresso.json"
const VERSAO := 1

var caminho := ARQUIVO_PADRAO
var completas: Array[String] = []
## Quando foi salvo pela última vez (data e hora local, ISO 8601).
var atualizado := ""


static func carregar(arquivo: String = ARQUIVO_PADRAO) -> Progresso:
	var p := Progresso.new()
	p.caminho = arquivo
	if not FileAccess.file_exists(arquivo):
		return p
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(arquivo)) != OK:
		push_warning("progresso ilegível em %s; começando do zero" % arquivo)
		return p
	var dados = json.data
	if dados is Dictionary:
		p.atualizado = str(dados.get("atualizado", ""))
	if dados is Dictionary and dados.get("completas") is Array:
		for nome in dados["completas"]:
			if nome is String and not p.completas.has(nome):
				p.completas.append(nome)
	return p


func completa(missao: String) -> bool:
	return completas.has(missao)


func marcar(missao: String, feita: bool) -> void:
	if feita and not completas.has(missao):
		completas.append(missao)
	elif not feita:
		completas.erase(missao)
	salvar()


func salvar() -> bool:
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	if arquivo == null:
		push_warning("não deu para salvar o progresso em %s" % caminho)
		return false
	atualizado = Time.get_datetime_string_from_system()
	arquivo.store_string(JSON.stringify({"versao": VERSAO, "completas": completas, "atualizado": atualizado}, "\t") + "\n")
	return true
