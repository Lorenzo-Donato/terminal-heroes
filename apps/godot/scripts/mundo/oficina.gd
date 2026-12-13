class_name Oficina
extends Node2D
## A história fica no save. As duas luzes dependem de leituras atuais do laboratório.
var palco: Teatro
var mestre: Pinguim
var halo := Sprite2D.new()
var visor := Label.new()
var pulso := Sprite2D.new()
var bancada: Vector2
var abrigo: Vector2
var destino: Vector2
var pausa := 5.0
var chamada := false


func instalar(teatro: Teatro, crt: Vector2i) -> void:
	palco = teatro
	var mundo := palco.mundo
	mestre = palco.elenco.Kernel
	mundo.add_child(self)
	position = Estacao.centro(crt)
	bancada = mestre.position
	abrigo = bancada
	var origem := mundo.celula_de(bancada)
	for delta in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
		var alvo: Vector2i = origem + delta
		if alvo.distance_to(crt) < 2.5 or _ocupada(alvo):
			continue
		if mundo.mapa.andavel(alvo) and mundo.mapa.sala("entrada").rect.has_point(alvo):
			abrigo = Estacao.centro(alvo)
			break
	destino = bancada
	var luz := GradientTexture2D.new()
	luz.width = 160
	luz.height = 120
	luz.fill = GradientTexture2D.FILL_RADIAL
	luz.fill_from = Vector2(0.5, 0.5)
	luz.fill_to = Vector2(1, 0.5)
	luz.gradient = Gradient.new()
	luz.gradient.colors = PackedColorArray([Color("#ffce72ab"), Color("#ff913900")])
	halo.texture = luz
	halo.z_index = 2
	halo.position.y = -15
	add_child(halo)
	pulso.texture = preload("res://assets/ui/balao.png")
	pulso.region_enabled = true
	pulso.region_rect = Rect2(54, 80, 164, 98)
	pulso.scale = Vector2.ONE * 0.32
	pulso.position = Vector2(69, -41)
	pulso.z_index = 4
	add_child(pulso)
	visor.position = Vector2(45, -51)
	visor.size = Vector2(48, 16)
	visor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	visor.add_theme_font_size_override("font_size", 10)
	visor.add_theme_color_override("font_color", Color("#163148"))
	visor.z_index = 5
	add_child(visor)
	iluminar(-1)
	pulso.hide()
	visor.hide()


func _ocupada(alvo: Vector2i) -> bool:
	for ator: Pinguim in palco.elenco.values():
		if palco.mundo.celula_de(ator.position) == alvo:
			return true
	return alvo == palco.mundo.mapa.npc


func _draw() -> void:
	# Chicote do farol, encaixado na traseira do CRT.
	var fio := PackedVector2Array([Vector2(-8, -15), Vector2(-24, -15), Vector2(-28, -19),
		Vector2(-28, -30), Vector2(-24, -34), Vector2(0, -34), Vector2(0, -40)])
	draw_polyline(fio, Color("#102231"), 4)
	draw_polyline(fio, Color("#ffb451" if halo.visible else "#508194"), 1)
	for x in [-22, -15, -8]:
		draw_rect(Rect2(x, -36, 3, 5), Color("#26333c"))


func iluminar(valor: int) -> void:
	halo.visible = valor == 1
	queue_redraw()
	if halo.visible:
		mestre.direcao = Pinguins.direcao_de(position - mestre.position)


func responder(confirmada: bool) -> void:
	if chamada == confirmada:
		return
	chamada = confirmada
	pulso.visible = chamada
	visor.visible = chamada
	visor.text = Roteiro.fala("kernel.codigo")
	if chamada:
		palco._agendar("kernel.lume")
	else:
		palco.fila.erase("kernel.lume")


func _physics_process(delta: float) -> void:
	if palco.ator == mestre:
		return
	mestre.entrada = Vector2.ZERO
	if not palco.mundo.roteador.movimento_livre() or palco.rota.viajando or palco.rota.local != 0:
		return
	if mestre.position.distance_to(palco.mundo.jogador.position) < 48:
		return
	pausa -= delta
	if pausa > 0:
		return
	var passo := destino - mestre.position
	if passo.length() < 1:
		mestre.direcao = Pinguins.direcao_de(position - mestre.position) if destino == bancada else 0
		destino = abrigo if destino == bancada else bancada
		pausa = 8 if halo.visible else 4
	else:
		mestre.entrada = passo.limit_length(45 * delta) / (mestre.velocidade * delta)
