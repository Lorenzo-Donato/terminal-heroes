extends SceneTree
## Captura a vinheta e o indicador com o renderizador gráfico, sem alterar um save do jogador.
## TH_SCREENSHOT=/tmp/estacao.png godot --path apps/godot --script res://testes/captura_estacao.gd


func _initialize() -> void:
	_capturar.call_deferred()


func _capturar() -> void:
	var caminho := OS.get_environment("TH_SCREENSHOT")
	if caminho.is_empty() or DisplayServer.get_name() == "headless":
		printerr("TH_SCREENSHOT precisa apontar para um PNG e a Godot deve ter um display gráfico")
		quit(1)
		return
	var estacao: Estacao = preload("res://cenas/estacao.tscn").instantiate()
	estacao.conectar_terminal = false
	estacao.teclado_move_jogador = false
	estacao.arquivo_progresso = "user://captura-estacao-descartavel.json"
	root.add_child(estacao)
	estacao.jogador.position = estacao._radio.objeto.position + Vector2(0, 36)
	estacao.jogador.get_node("Camera").reset_smoothing()
	var equipamento := estacao._radio.observador.equipamento
	equipamento.definir(EstadoEquipamento.Estado.INOPERANTE)
	equipamento.definir(EstadoEquipamento.Estado.EM_RECUPERACAO)
	equipamento.definir(EstadoEquipamento.Estado.OPERACIONAL)
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	var erro := root.get_texture().get_image().save_png(caminho)
	print("captura_estacao: ", caminho, " (", DisplayServer.get_name(), ")")
	quit(0 if erro == OK and estacao._radio._vinheta.visible else 1)
