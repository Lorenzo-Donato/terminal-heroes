class_name DescarteCampanhas
extends Node
## Uma pendência por identidade. O labd confirma o descarte pelo código de saída.

const PASTA_FILA := "descarte"
const INTERVALO := 30.0

var pasta_saves := Saves.PASTA
var _tempo := 0.0
var _pid := -1
var _atual := ""
var _rodada := PackedStringArray()


static func registrar(campanha: String, pasta: String) -> bool:
	if not Progresso.identidade_valida(campanha):
		return false
	var marcador := pasta.path_join(PASTA_FILA).path_join(campanha)
	var absoluto := ProjectSettings.globalize_path(marcador)
	return DirAccess.dir_exists_absolute(absoluto) or DirAccess.make_dir_recursive_absolute(absoluto) == OK


static func pendentes(pasta: String) -> PackedStringArray:
	var pasta_fila := pasta.path_join(PASTA_FILA)
	var fila := PackedStringArray()
	var diretorio := DirAccess.open(pasta_fila)
	if diretorio == null:
		return fila
	for campanha in diretorio.get_directories():
		if Progresso.identidade_valida(campanha):
			fila.append(campanha)
	return fila


static func confirmar(campanha: String, pasta: String) -> void:
	if Progresso.identidade_valida(campanha):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(pasta.path_join(PASTA_FILA).path_join(campanha)))


static func pode_descartar(campanha: String, pasta: String) -> bool:
	if not Progresso.identidade_valida(campanha):
		return false
	for espaco in range(1, Saves.QUANTOS + 1):
		var arquivo := Saves.caminho(espaco, pasta)
		if _preservar(arquivo, campanha):
			return false
	return pasta != Saves.PASTA or Saves.legado_importado(pasta) or not _preservar(Saves.ANTIGO, campanha)


static func _preservar(arquivo: String, campanha: String) -> bool:
	if not FileAccess.file_exists(arquivo):
		return false
	var p := Progresso.carregar(arquivo)
	return p.campanha.is_empty() or p.identidade_gravada and p.campanha == campanha


func _process(delta: float) -> void:
	if _pid > 0:
		if OS.is_process_running(_pid):
			return
		if OS.get_process_exit_code(_pid) == 0:
			confirmar(_atual, pasta_saves)
		_pid = -1
	if _rodada.is_empty():
		_tempo -= delta
		if _tempo > 0.0:
			return
		_tempo = INTERVALO
		_rodada = pendentes(pasta_saves)
	while not _rodada.is_empty():
		_atual = _rodada[0]
		_rodada.remove_at(0)
		if pode_descartar(_atual, pasta_saves):
			_pid = _iniciar(_atual)
			break


func solicitar_tentativa() -> void:
	_tempo = 0.0


func _iniciar(campanha: String) -> int:
	var partes := ClienteLabd.comando_descarte(OS.get_name(), ClienteLabd.caminho_padrao(),
		ClienteLabd.distro_do_wsl(), campanha)
	return OS.create_process(partes[0], partes.slice(1))
