extends SceneTree
## Testes da estação (M3) com física de verdade: andar, colidir, câmera e interações.
## godot --headless --path apps/godot --script res://testes/estacao.gd

var _falhas := 0
var _estacao: Estacao
var _etapa := 0
var _quadros := 0
var _inicio := Vector2.ZERO


func _initialize() -> void:
	_estacao = load("res://cenas/estacao.tscn").instantiate()
	root.add_child(_estacao)


func conferir(certo: bool, mensagem: String) -> void:
	if not certo:
		_falhas += 1
		printerr("FALHOU: ", mensagem)


## Uma etapa por vez, cada uma com alguns quadros de física.
func _physics_process(_delta: float) -> bool:
	_quadros += 1
	var j := _estacao.jogador
	match _etapa:
		0:
			conferir(j.sprite.animation == "parado_norte", "jogador começa parado, olhando a porta")
			conferir(_estacao.interativo_perto().is_empty(), "nada perto no começo")
			j.controlado = false # o teste escreve em entrada no lugar do teclado
			_inicio = j.position
			j.entrada = Vector2(1, 1).normalized()
			_proxima()
		1:
			if _quadros == 30:
				var andado := j.position - _inicio
				conferir(absf(andado.x - andado.y) < 0.5 and andado.x > 20, "anda na diagonal: %s" % andado)
				conferir(j.sprite.animation == "andar_sudeste", "anima andando para sudeste")
				var esperado := j.velocidade * 30.0 / Engine.physics_ticks_per_second
				conferir(absf(andado.length() - esperado) < 1.0, "diagonal na mesma velocidade (%.1f de %.1f)" % [andado.length(), esperado])
				j.entrada = Vector2.UP
				_proxima()
		2:
			if _quadros == 240: # tempo de sobra para bater na parede de cima
				conferir(j.position.y >= Estacao.PAREDE_TOPO and j.position.y < Estacao.PAREDE_TOPO + 12,
					"parede de cima segura o jogador (y = %.1f)" % j.position.y)
				conferir(j.sprite.animation == "andar_norte", "anima andando para o norte")
				j.entrada = Vector2.ZERO
				j.position = Vector2(600, 200) # embaixo do CRT
				j.entrada = Vector2.UP
				_proxima()
		3:
			if _quadros == 120:
				conferir(j.position.y > 124 and j.position.y < 150, "mesa do CRT colide (y = %.1f)" % j.position.y)
				conferir(_estacao.interativo_perto().get("nome") == "crt", "CRT ao alcance")
				j.entrada = Vector2.ZERO
				j.position = _estacao.npc.position + Vector2(24, 8)
				_proxima()
		4:
			if _quadros == 2:
				conferir(j.sprite.animation.begins_with("parado_"), "parado sem entrada")
				conferir(_estacao.interagir() == "npc", "conversa com o NPC")
				conferir(_estacao.fala_visivel().contains("ls"), "NPC fala do terminal")
				conferir(_estacao.npc.direcao == Pinguins.direcao_de(Vector2(24, 8)), "NPC vira para o jogador")
				conferir(_estacao.interagir() == "" and _estacao.fala_visivel() == "", "interagir de novo fecha a fala")
				j.position = Vector2(Estacao.LARGURA / 2.0, Estacao.PAREDE_TOPO + 10)
				_proxima()
		5:
			if _quadros == 2:
				conferir(_estacao.interagir() == "porta", "porta ao alcance")
				conferir(_estacao.fala_visivel().contains("permissão"), "porta trancada fala de permissão")
				j.position = Vector2(384, 300)
				_proxima()
		6:
			if _quadros == 30:
				conferir(_estacao.fala_visivel() == "", "a fala fecha ao se afastar")
				var camera: Camera2D = j.get_node("Camera")
				conferir(camera.is_current() and camera.limit_right == Estacao.LARGURA and camera.limit_bottom == Estacao.ALTURA,
					"câmera segue o jogador, presa à sala")
				print("estacao: ", "todas as verificações passaram" if _falhas == 0 else "%d falha(s)" % _falhas)
				quit(0 if _falhas == 0 else 1)
				return true
	if _quadros > 600:
		conferir(false, "etapa %d não terminou" % _etapa)
		quit(1)
		return true
	return false


func _proxima() -> void:
	_etapa += 1
	_quadros = 0
