extends SceneTree
## Bancada manual para teclado físico. Usa arquivos descartáveis e o labd/WSL instalado.
## Godot_v4.7.2-stable_win64_console.exe --path apps/godot --script res://testes/teclado_abnt2.gd

var _estacao: Estacao


func _finalize() -> void:
	for caminho in [
		"user://teste-abnt2-%d.json" % OS.get_process_id(),
		"user://teste-abnt2-%d.cfg" % OS.get_process_id(),
	]:
		if FileAccess.file_exists(caminho):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(caminho))


func _initialize() -> void:
	_abrir.call_deferred()


func _abrir() -> void:
	_estacao = preload("res://cenas/estacao.tscn").instantiate()
	_estacao.arquivo_progresso = "user://teste-abnt2-%d.json" % OS.get_process_id()
	_estacao.arquivo_configuracoes = "user://teste-abnt2-%d.cfg" % OS.get_process_id()
	_estacao.conectar_terminal = true
	_estacao.teclado_move_jogador = true
	root.add_child(_estacao)
	await process_frame
	_estacao.abrir_terminal("who-am-i")
	print("ABNT2: arquivos de save e configuração exclusivos deste processo; digite caracteres e atalhos no CRT.")
