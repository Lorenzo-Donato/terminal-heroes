class_name Progresso
extends RefCounted
## O progresso salvo (M5): as missões concluídas, num JSON em user://. O labd confere o estado de
## verdade; isto só lembra o que já foi conquistado entre uma partida e outra.

const ARQUIVO_PADRAO := "user://progresso.json"
const VERSAO := 2

var caminho := ARQUIVO_PADRAO
var completas: Array[String] = []
## Identidade da campanha, independente do número do slot e do caminho do save.
var campanha := Crypto.new().generate_random_bytes(16).hex_encode()
## Quando foi salvo pela última vez (data e hora local, ISO 8601).
var atualizado := ""


static func carregar(arquivo: String = ARQUIVO_PADRAO) -> Progresso:
	var p := Progresso.new()
	p.caminho = arquivo
	if not FileAccess.file_exists(arquivo):
		return p
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(arquivo)) != OK:
		push_warning("save ilegível / unreadable save: %s" % arquivo)
		p.campanha = "" # não sobrescreve nem abre outro Linux sobre metadados ilegíveis
		return p
	var dados = json.data
	if dados is Dictionary:
		p.atualizado = str(dados.get("atualizado", ""))
		var identidade := str(dados.get("campanha", ""))
		if identidade.length() == 32 and identidade.to_lower() == identidade and identidade.is_valid_hex_number(false):
			p.campanha = identidade
		elif dados.get("versao", 1) != 1:
			p.campanha = ""
		if dados.get("versao", 1) != 1 and dados.get("versao", 1) != 2:
			p.campanha = ""
	else:
		p.campanha = ""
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
	if campanha.length() != 32 or not campanha.is_valid_hex_number(false):
		return false
	var temporario := caminho + ".tmp-%d" % OS.get_process_id()
	var arquivo := FileAccess.open(temporario, FileAccess.WRITE)
	if arquivo == null:
		push_warning("não deu para salvar o progresso em %s" % caminho)
		return false
	atualizado = Time.get_datetime_string_from_system()
	arquivo.store_string(JSON.stringify({"versao": VERSAO, "campanha": campanha, "completas": completas, "atualizado": atualizado}, "\t") + "\n")
	arquivo.flush()
	var erro := arquivo.get_error()
	arquivo.close()
	if erro != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporario), ProjectSettings.globalize_path(caminho)) == OK
