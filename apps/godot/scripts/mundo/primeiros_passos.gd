class_name PrimeirosPassos
extends RefCounted

const MISSAO := "first-boot"
const ARQUIVOS := ["sinal.txt", "pasta.txt", "lista.txt", "recado.txt", "recuperado.txt"]


static func erro_save() -> String:
	return Configuracoes.localizar("Não foi possível gravar o progresso de The First Boot.")


static func dica(etapa: int, nivel: int) -> String:
	var etapas: Array = CatalogoIdiomas.buscar(Configuracoes.idioma_ativo, "pedagogia", MISSAO, {}).get("dicas", [])
	if etapa < 0 or etapa >= etapas.size():
		return ""
	return str(etapas[etapa][clampi(nivel, 0, etapas[etapa].size() - 1)])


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
			return Configuracoes.localizar("%s está em ~/treino. Repita a gravação com ~/ antes do nome para entregar em casa.") % nome
		return Configuracoes.localizar("%s ainda não foi encontrado em ~/. Confira o nome e o destino.") % nome
	if existe == true and legivel == false:
		return Configuracoes.localizar("%s existe, mas o usuário penguin não consegue lê-lo. Confira as permissões.") % nome
	if legivel == true:
		if nome == "pasta.txt":
			return Configuracoes.localizar("Veja cat ~/pasta.txt. Se o caminho não termina em /treino, entre com cd ~/treino e grave o pwd novamente.")
		if nome == "lista.txt":
			return Configuracoes.localizar("Confira cat ~/lista.txt. Nomes extras? Dentro de ~/treino, use ls -1 boletim.txt mapa.txt > ~/lista.txt.")
		return Configuracoes.localizar("%s foi encontrado. Confira se o conteúdo corresponde ao enunciado.") % nome
	return Configuracoes.localizar("Laboratório ainda não confirmou esta etapa.")
