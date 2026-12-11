class_name Saves
extends RefCounted
## Os espaços de jogo salvo: três arquivos em user://saves, um Progresso cada. O progresso de antes
## dos espaços (user://progresso.json) vira o espaço 1 na primeira vez.

const QUANTOS := 3
const PASTA := "user://saves"
const ANTIGO := "user://progresso.json"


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
		return Configuracoes.texto("Espaço %d — vazio", "Slot %d — empty") % espaco
	var quando := str(r["atualizado"]).replace("T", " ").left(16)
	return Configuracoes.texto("Espaço %d — %d de %d missões%s", "Slot %d — %d of %d missions%s") % [
		espaco, r["concluidas"], r["total"], ("  ·  " + quando) if not quando.is_empty() else ""]


## Começa um jogo novo no espaço (apaga o que havia nele) e devolve o caminho do arquivo.
static func novo(espaco: int, pasta := PASTA) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(pasta))
	var p := Progresso.carregar(caminho(espaco, pasta))
	p.completas.clear()
	p.salvar()
	return p.caminho


static func apagar(espaco: int, pasta := PASTA) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(caminho(espaco, pasta)))


static func algum(pasta := PASTA) -> bool:
	for espaco in range(1, QUANTOS + 1):
		if existe(espaco, pasta):
			return true
	return false


## Traz o progresso de antes dos espaços para o espaço 1, se ele ainda estiver vazio.
static func migrar(antigo := ANTIGO, pasta := PASTA) -> bool:
	if not FileAccess.file_exists(antigo) or existe(1, pasta):
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(pasta))
	var p := Progresso.carregar(antigo)
	p.caminho = caminho(1, pasta)
	return p.salvar()
