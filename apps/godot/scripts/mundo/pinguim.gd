class_name Pinguim
extends CharacterBody2D
## Um pinguim no mundo: sprite de 8 direções com os pés na origem, colisão só nos pés e
## movimento normalizado (a diagonal não é mais rápida). O jogador controla um; os NPCs recebem trajetos do mundo ou do Teatro.

@export var personagem := "peng-000"
@export var controlado := false
@export var velocidade := 110.0
## Velocidade com Shift segurado.
@export var velocidade_correndo := 190.0
## Direção inicial, índice em Pinguins.DIRECOES (0 = sul, de frente).
@export_range(0, 7) var direcao := 0

## Direção pedida neste quadro. Os testes escrevem aqui em vez de simular teclas.
var entrada := Vector2.ZERO
## Correndo neste quadro (Shift para o jogador; os testes escrevem aqui).
var correndo := false
var sprite: AnimatedSprite2D


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = Pinguins.quadros(personagem)
	sprite.centered = false
	sprite.offset = -Pinguins.PES
	add_child(sprite)
	var pes := CollisionShape2D.new()
	var forma := CapsuleShape2D.new()
	forma.radius = 5.0
	forma.height = 16.0
	pes.shape = forma
	pes.rotation = PI / 2.0 # cápsula deitada: a largura do pinguim, pouca profundidade
	pes.position = Vector2(0, -3)
	add_child(pes)
	_animar(false)


func _physics_process(_delta: float) -> void:
	if controlado:
		entrada = Input.get_vector("mover_esquerda", "mover_direita", "mover_cima", "mover_baixo")
		correndo = Input.is_action_pressed("correr")
	velocity = velocidade_para(entrada, velocidade_correndo if correndo else velocidade)
	var andando := velocity.length() > 0.0
	if andando:
		direcao = Pinguins.direcao_de(velocity)
		# Em repouso, a correção de penetração deslocaria o NPC a cada esbarrão.
		move_and_slide()
	_animar(andando)


## Velocidade para uma direção pedida: nunca mais rápida que `maxima`, nem na diagonal.
static func velocidade_para(pedido: Vector2, maxima: float) -> Vector2:
	return pedido.limit_length(1.0) * maxima


func _animar(andando: bool) -> void:
	var nome: String = ("andar_" if andando else "parado_") + Pinguins.DIRECOES[direcao]
	sprite.speed_scale = velocidade_correndo / velocidade if andando and correndo else 1.0
	if sprite.animation != nome:
		sprite.play(nome)


## Índice do ponto mais perto de `origem` a no máximo `alcance`, ou -1.
static func mais_proximo(origem: Vector2, pontos: Array, alcance: float) -> int:
	var melhor := -1
	var menor := alcance
	for i in pontos.size():
		var distancia := origem.distance_to(pontos[i])
		if distancia <= menor:
			melhor = i
			menor = distancia
	return melhor
