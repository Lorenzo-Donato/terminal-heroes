class_name Saves
extends RefCounted
## Os espaços de jogo salvo: três arquivos em user://saves, um Progresso cada. O progresso de antes
## dos espaços (user://progresso.json) vira o espaço 1 na primeira vez.

const QUANTOS := 3
const PASTA := "user://saves"
const ANTIGO := "user://progresso.json"
const MIGRACAO := ".legado-importado"


static func caminho(espaco: int, pasta := PASTA) -> String:
	return pasta.path_join("espaco-%d.json" % espaco)


static func existe(espaco: int, pasta := PASTA) -> bool:
	return FileAccess.file_exists(caminho(espaco, pasta))


## Resumo para a tela de jogos salvos: {existe, concluidas, total, atualizado}.
static func resumo(espaco: int, pasta := PASTA) -> Dictionary:
	if not existe(espaco, pasta):
		return {"existe": false, "concluidas": 0, "total": Campanha.MISSOES.size(), "atualizado": ""}
	var p := Progresso.carregar(caminho(espaco, pasta))
	return {"existe": true, "concluidas": Campanha.concluidas(p), "total": Campanha.MISSOES.size(), "atualizado": p.atualizado}


static func texto(espaco: int, pasta := PASTA) -> String:
	var r := resumo(espaco, pasta)
	if not r["existe"]:
		return CatalogoIdiomas.localizar("Espaço %d — vazio") % espaco
	var quando := str(r["atualizado"]).replace("T", " ").left(16)
	return CatalogoIdiomas.localizar("Espaço %d — %d de %d missões%s") % [
		espaco, r["concluidas"], r["total"], ("  ·  " + quando) if not quando.is_empty() else ""]


## Começa um jogo novo no espaço (apaga o que havia nele) e devolve o caminho do arquivo.
static func novo(espaco: int, pasta := PASTA, tutorial := false) -> String:
	if not _agendar_descarte(espaco, pasta):
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(pasta))
	var p := Progresso.new()
	p.caminho = caminho(espaco, pasta)
	p.tutorial_ativo = tutorial
	return p.caminho if p.salvar() else ""


static func apagar(espaco: int, pasta := PASTA) -> bool:
	if not existe(espaco, pasta):
		return true
	return _agendar_descarte(espaco, pasta) and DirAccess.remove_absolute(
		ProjectSettings.globalize_path(caminho(espaco, pasta))) == OK


static func _agendar_descarte(espaco: int, pasta: String) -> bool:
	# Apagar o slot 1 não pode reativar a migração legada na próxima abertura do menu.
	if espaco == 1 and FileAccess.file_exists(ANTIGO) and not _marcar_migracao(pasta):
		return false
	if not existe(espaco, pasta):
		return true
	var p := Progresso.carregar(caminho(espaco, pasta))
	if not p.identidade_gravada or p.campanha.is_empty():
		return true
	# Registra antes da troca. A fila ignora enquanto qualquer slot ainda referenciar a campanha.
	return DescarteCampanhas.registrar(p.campanha, pasta)


static func algum(pasta := PASTA) -> bool:
	for espaco in range(1, QUANTOS + 1):
		if existe(espaco, pasta):
			return true
	return false


## Traz o progresso de antes dos espaços para o espaço 1, se ele ainda estiver vazio.
static func migrar(antigo := ANTIGO, pasta := PASTA) -> bool:
	if not FileAccess.file_exists(antigo) or legado_importado(pasta) or existe(1, pasta):
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(pasta))
	var p := Progresso.carregar(antigo)
	p.caminho = caminho(1, pasta)
	p.identidade_gravada = false
	return p.salvar() and _marcar_migracao(pasta)


static func legado_importado(pasta: String) -> bool:
	return DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(pasta.path_join(MIGRACAO)))


static func _marcar_migracao(pasta: String) -> bool:
	return legado_importado(pasta) or DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(pasta.path_join(MIGRACAO))) == OK
