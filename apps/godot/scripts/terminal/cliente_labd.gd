class_name ClienteLabd
extends Node
## Inicia o labd como processo filho ("labd servir") e conversa por stdin/stdout.
## Só a Godot e o labd enxergam esse canal: nenhum socket aberto na máquina.

signal mensagem_recebida(mensagem: Dictionary)
signal desconectado(motivo: String)

var _canal: FileAccess
var _erros: FileAccess
var _pid := -1
var _pendente := PackedByteArray()


## Caminho do labd: variável TH_LABD, ou o build do repositório (build/libs/labd/labd).
static func caminho_padrao() -> String:
	var definido := OS.get_environment("TH_LABD")
	if not definido.is_empty():
		return definido
	return ProjectSettings.globalize_path("res://").path_join("../../build/libs/labd/labd").simplify_path()


func iniciar(caminho: String = caminho_padrao()) -> bool:
	if not FileAccess.file_exists(caminho):
		desconectado.emit("labd não encontrado em " + caminho)
		return false
	var processo := OS.execute_with_pipe(caminho, PackedStringArray(["servir"]), false)
	if processo.is_empty():
		desconectado.emit("não foi possível iniciar o labd")
		return false
	_canal = processo["stdio"]
	_erros = processo["stderr"]
	_pid = processo["pid"]
	enviar(ProtocoloLabd.ola())
	return true


func conectado() -> bool:
	return _pid > 0 and OS.is_process_running(_pid)


func enviar(mensagem: Dictionary) -> void:
	if _canal == null:
		return
	_canal.store_string(ProtocoloLabd.codificar(mensagem))
	_canal.flush()


func _process(_delta: float) -> void:
	if _canal == null:
		return
	_ler_disponivel()
	if not conectado():
		_encerrar("o labd terminou: " + _erros.get_as_text().strip_edges())


func _ler_disponivel() -> void:
	var bloco := _canal.get_buffer(1 << 20)
	if bloco.is_empty():
		return
	_pendente.append_array(bloco)
	var inicio := 0
	for i in _pendente.size():
		if _pendente[i] == 10:
			_entregar(_pendente.slice(inicio, i).get_string_from_utf8())
			inicio = i + 1
	_pendente = _pendente.slice(inicio)


func _entregar(linha: String) -> void:
	var mensagem := ProtocoloLabd.decodificar(linha)
	if not mensagem.is_empty():
		mensagem_recebida.emit(mensagem)


func _encerrar(motivo: String) -> void:
	_canal = null
	_pid = -1
	desconectado.emit(motivo)


func _exit_tree() -> void:
	if conectado():
		OS.kill(_pid)
