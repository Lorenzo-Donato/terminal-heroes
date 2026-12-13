class_name Progresso
extends RefCounted
## O progresso salvo (M5): as missões concluídas, num JSON em user://. O labd confere o estado de
## verdade; isto só lembra o que já foi conquistado entre uma partida e outra.

const ARQUIVO_PADRAO := "user://progresso.json"
const VERSAO := 2

## O prólogo é optativo. Os índices preservam o progresso de saves anteriores.
var historia := {}
var minutos := 8 * 60
var amizade_mina := 0
var ultimo_cha := -1
var tutorial_ativo := false
var etapas_tutorial: Array[int] = []
var conceitos_descobertos: Array[String] = []
var caminho := ARQUIVO_PADRAO
var completas: Array[String] = []
var reinicios_pendentes: Array[String] = []
## Identidade da campanha, independente do número do slot e do caminho do save.
var campanha := Crypto.new().generate_random_bytes(16).hex_encode()
var identidade_gravada := false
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
		p.historia = _ler_historia(dados)
		p.minutos = _numero(dados, "minutos", 480, 1000000000)
		p.amizade_mina = _numero(dados, "amizade_mina", 0, 10)
		p.ultimo_cha = _numero(dados, "ultimo_cha", -1, p.minutos / 1440)
		p.tutorial_ativo = dados.get("tutorial_ativo", false) == true
		p.etapas_tutorial = _ler_etapas(dados.get("etapas_tutorial"))
		p.atualizado = str(dados.get("atualizado", ""))
		var identidade := str(dados.get("campanha", ""))
		if identidade_valida(identidade):
			p.campanha = identidade
			p.identidade_gravada = true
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
	if dados is Dictionary and dados.get("reinicios_pendentes") is Array:
		for nome in dados["reinicios_pendentes"]:
			if nome is String and (nome in Campanha.MISSOES or nome == PrimeirosPassos.MISSAO or nome in ["two-penguin-review", "treino", Campanha.SINAIS, Campanha.LINUX, Campanha.VIGIA]):
				if not p.reinicios_pendentes.has(nome):
					p.reinicios_pendentes.append(nome)
	if dados is Dictionary:
		p._recuperar_conceitos(dados.get("conceitos_descobertos"))
	return p


static func _numero(dados: Dictionary, id: String, padrao: int, limite: int) -> int:
	var numero: Variant = dados.get(id)
	if (numero is int or numero is float) and numero >= 0 and numero <= limite:
		return int(numero)
	return padrao


func compartilhar_cha() -> bool:
	var dia := minutos / 1440
	if ultimo_cha == dia:
		return false
	var anterior := ultimo_cha
	var pontos := amizade_mina
	var primeiro := not historia.has("mina.cha")
	historia["mina.cha"] = "Bruma"
	ultimo_cha = dia
	amizade_mina = mini(10, pontos + 1)
	if salvar():
		return true
	if primeiro:
		historia.erase("mina.cha")
	ultimo_cha = anterior
	amizade_mina = pontos
	return false


static func _ler_historia(dados: Dictionary) -> Dictionary:
	var memoria := {}
	if dados.get("historia") is Dictionary:
		for id in dados.historia:
			var pessoa: Variant = dados.historia[id]
			if not pessoa is String or not id in Roteiro.CENAS:
				continue
			if id in Roteiro.ESCOLHAS and not pessoa in Roteiro.ESCOLHAS[id]:
				continue
			if pessoa in Roteiro.ELENCO or pessoa in ["Aurora", "Clank", "Bruma", "Sol", "legado"]:
				memoria[id] = pessoa
	elif dados.get("completas") is Array:
		# A campanha antiga já passou por essas transições.
		for id in dados.completas:
			if id is String and (id in Campanha.MISSOES or id in [PrimeirosPassos.MISSAO, Campanha.REVISAO]):
				memoria[id] = "legado"
	return memoria


static func _ler_etapas(dados: Variant) -> Array[int]:
	var etapas: Array[int] = []
	var total := ColecaoHandbook.trilha(PrimeirosPassos.MISSAO).size()
	if dados is Array:
		for valor in dados:
			if (valor is float or valor is int) and valor >= 0 and valor < total and int(valor) == valor:
				var etapa := int(valor)
				if not etapas.has(etapa):
					etapas.append(etapa)
	return etapas


func _recuperar_conceitos(dados: Variant) -> void:
	if dados is Array:
		for id in dados:
			if id is String and not conceitos_descobertos.has(id):
				conceitos_descobertos.append(id)
	ColecaoHandbook.incluir(conceitos_descobertos, PrimeirosPassos.MISSAO, etapas_tutorial)
	for missao in completas:
		ColecaoHandbook.incluir_missao(conceitos_descobertos, missao)


static func identidade_valida(identidade: String) -> bool:
	if identidade.length() != 32:
		return false
	for caractere in identidade:
		if not "0123456789abcdef".contains(caractere):
			return false
	return true


func completa(missao: String) -> bool:
	return completas.has(missao) and not reinicios_pendentes.has(missao)


func solicitar_reinicio(missao: String) -> bool:
	if reinicios_pendentes.has(missao):
		return true
	reinicios_pendentes.append(missao)
	if salvar():
		return true
	reinicios_pendentes.erase(missao)
	return false


func confirmar_reinicio(missao: String) -> bool:
	var pendente := reinicios_pendentes.has(missao)
	reinicios_pendentes.erase(missao)
	if marcar(missao, false):
		return true
	if pendente:
		reinicios_pendentes.append(missao)
	return false


func marcar(missao: String, feita: bool) -> bool:
	var anterior := completas.duplicate()
	if feita and not completas.has(missao):
		completas.append(missao)
	elif not feita:
		completas.erase(missao)
	if salvar():
		return true
	completas = anterior
	return false


func salvar() -> bool:
	if not identidade_valida(campanha):
		return false
	if identidade_gravada and not ainda_no_slot():
		return false
	var temporario := caminho + ".tmp-%d" % OS.get_process_id()
	var arquivo := FileAccess.open(temporario, FileAccess.WRITE)
	if arquivo == null:
		push_warning("não deu para salvar o progresso em %s" % caminho)
		return false
	var agora := Time.get_datetime_string_from_system()
	var dados := {"versao": VERSAO, "campanha": campanha, "completas": completas,
		"atualizado": agora, "reinicios_pendentes": reinicios_pendentes,
		"minutos": minutos, "amizade_mina": amizade_mina, "ultimo_cha": ultimo_cha,
		"historia": historia, "tutorial_ativo": tutorial_ativo, "etapas_tutorial": etapas_tutorial,
		"conceitos_descobertos": conceitos_descobertos}
	arquivo.store_string(JSON.stringify(dados, "\t") + "\n")
	arquivo.flush()
	var erro := arquivo.get_error()
	arquivo.close()
	if erro != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporario))
		return false
	var salvo := DirAccess.rename_absolute(ProjectSettings.globalize_path(temporario), ProjectSettings.globalize_path(caminho)) == OK
	if salvo:
		identidade_gravada = true
		atualizado = agora
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporario))
	return salvo


func ativar_tutorial(ativo: bool) -> bool:
	if tutorial_ativo == ativo:
		return true
	tutorial_ativo = ativo
	if salvar():
		return true
	tutorial_ativo = not ativo
	return false


func registrar_aprendizado(missao: String, cumpridas: Array[int]) -> bool:
	var anteriores := conceitos_descobertos.duplicate()
	var etapas_anteriores := etapas_tutorial.duplicate()
	ColecaoHandbook.incluir(conceitos_descobertos, missao, cumpridas)
	if missao == PrimeirosPassos.MISSAO:
		etapas_tutorial = _ler_etapas(etapas_tutorial + cumpridas)
	if (conceitos_descobertos == anteriores and etapas_tutorial == etapas_anteriores) or salvar():
		return true
	conceitos_descobertos = anteriores
	etapas_tutorial = etapas_anteriores
	return false


func ainda_no_slot() -> bool:
	var atual := carregar(caminho)
	return atual.identidade_gravada and atual.campanha == campanha
