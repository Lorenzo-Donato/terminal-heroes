class_name Estacao
extends Node2D
## Primeira sala da estação polar (M3): o jogador anda em 8 direções, a câmera o segue dentro
## da sala, as paredes e os móveis colidem, e três coisas respondem ao botão de interagir:
## o CRT (abre o terminal vivo), o pinguim da estação (conversa) e a porta (trancada).
## Sem tileset ainda: chão, paredes e móveis são desenhados aqui, na paleta do jogo.

const LARGURA := 768
const ALTURA := 448
const PAREDE_TOPO := 64 # a face da parede de cima aparece na vista de cima baixa
const PAREDE := 16
const ALCANCE := 30.0 # distância dos pés até um objeto para interagir

const COR_CHAO_A := Color("#1b2a2e")
const COR_CHAO_B := Color("#203236")
const COR_JUNTA := Color("#13201f")
const COR_PAREDE := Color("#2b3f47")
const COR_PAREDE_TOPO := Color("#3d5661")
const COR_RODAPE := Color("#0f1a1c")
const COR_PORTA := Color("#4a3a2a")
const COR_AVISO := Color("#e0b44c")
const COR_TELA := Color("#0c1612")
const COR_FOSFORO := Color("#85c78a")
const POSICAO_CRT := Vector2(600, 124)

const FALAS := {
	"npc": "Bem-vindo à estação Antarctica! Aquele CRT ali fala com o servidor. Experimenta um ls.",
	"porta": "Trancada. Uma placa diz: \"Sala do servidor. Só com permissão.\"",
}

var jogador: Pinguim
var npc: Pinguim
## Coisas com que se interage: nome, ponto de interação (pés do jogador perto dele) e dica.
var interativos: Array[Dictionary] = []
var _dica: Label
var _caixa: PanelContainer
var _fala: Label


func _ready() -> void:
	Controles.registrar()
	y_sort_enabled = true
	_criar_paredes()
	var crt := Crt.new()
	crt.name = "CRT"
	crt.position = POSICAO_CRT
	add_child(crt)
	npc = _criar_pinguim("peng-npc", Vector2(200, 210), 1)
	jogador = _criar_pinguim("peng-000", Vector2(384, 320), 4)
	jogador.controlado = true
	_criar_camera()
	interativos = [
		{"nome": "crt", "ponto": POSICAO_CRT + Vector2(0, 14), "dica": "E: usar o terminal"},
		{"nome": "npc", "ponto": npc.position, "dica": "E: conversar"},
		{"nome": "porta", "ponto": Vector2(LARGURA / 2.0, PAREDE_TOPO + 8), "dica": "E: abrir a porta"},
	]
	_criar_interface()


func _process(_delta: float) -> void:
	var alvo := interativo_perto()
	_dica.text = "" if alvo.is_empty() or _caixa.visible else str(alvo["dica"])
	if _caixa.visible and alvo.is_empty():
		_caixa.hide()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("interagir"):
		interagir()
		get_viewport().set_input_as_handled()


## O interativo mais perto dos pés do jogador, dentro do alcance, ou {}.
func interativo_perto() -> Dictionary:
	var indice := mais_proximo(jogador.position, interativos.map(func(i: Dictionary) -> Vector2: return i["ponto"]), ALCANCE)
	return {} if indice < 0 else interativos[indice]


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


## Faz o que o objeto perto faz. Devolve o nome do objeto, ou "" se não havia nenhum.
func interagir() -> String:
	if _caixa.visible:
		_caixa.hide()
		return ""
	var alvo := interativo_perto()
	if alvo.is_empty():
		return ""
	var nome: String = alvo["nome"]
	if nome == "crt":
		get_tree().change_scene_to_file.call_deferred("res://cenas/terminal.tscn")
	else:
		if nome == "npc":
			npc.direcao = Pinguins.direcao_de(jogador.position - npc.position)
		_fala.text = FALAS[nome]
		_caixa.show()
	return nome


func fala_visivel() -> String:
	return _fala.text if _caixa.visible else ""


func _criar_pinguim(personagem: String, posicao: Vector2, direcao: int) -> Pinguim:
	var p := Pinguim.new()
	p.personagem = personagem
	p.position = posicao
	p.direcao = direcao
	add_child(p)
	return p


func _criar_paredes() -> void:
	var corpo := StaticBody2D.new()
	corpo.name = "Paredes"
	add_child(corpo)
	for r in [
		Rect2(0, 0, LARGURA, PAREDE_TOPO), # parede de cima (com a porta, que está trancada)
		Rect2(0, ALTURA - PAREDE, LARGURA, PAREDE),
		Rect2(0, 0, PAREDE, ALTURA),
		Rect2(LARGURA - PAREDE, 0, PAREDE, ALTURA),
	]:
		_retangulo_solido(corpo, r)


func _retangulo_solido(corpo: StaticBody2D, r: Rect2) -> void:
	var forma := CollisionShape2D.new()
	var retangulo := RectangleShape2D.new()
	retangulo.size = r.size
	forma.shape = retangulo
	forma.position = r.get_center()
	corpo.add_child(forma)


func _criar_camera() -> void:
	var camera := Camera2D.new()
	camera.name = "Camera"
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = LARGURA
	camera.limit_bottom = ALTURA
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	jogador.add_child(camera)
	camera.make_current()


func _criar_interface() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	_dica = Label.new()
	_dica.add_theme_font_size_override("font_size", 10)
	_dica.add_theme_color_override("font_color", COR_FOSFORO)
	_dica.position = Vector2(8, 340)
	camada.add_child(_dica)
	_caixa = PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(COR_TELA, 0.92)
	estilo.border_color = COR_FOSFORO
	estilo.set_border_width_all(1)
	estilo.set_content_margin_all(8)
	_caixa.add_theme_stylebox_override("panel", estilo)
	_caixa.position = Vector2(40, 280)
	_caixa.custom_minimum_size = Vector2(560, 0)
	_fala = Label.new()
	_fala.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fala.add_theme_font_size_override("font_size", 10)
	_fala.add_theme_color_override("font_color", Color("#d5e9c2"))
	_caixa.add_child(_fala)
	_caixa.hide()
	camada.add_child(_caixa)


func _draw() -> void:
	_desenhar_chao()
	_desenhar_paredes()


func _desenhar_chao() -> void:
	for y in range(PAREDE_TOPO, ALTURA, 32):
		for x in range(0, LARGURA, 32):
			var cor := COR_CHAO_A if (x / 32 + y / 32) % 2 == 0 else COR_CHAO_B
			draw_rect(Rect2(x, y, 32, 32), cor)
			draw_rect(Rect2(x, y, 32, 32), COR_JUNTA, false)


func _desenhar_paredes() -> void:
	draw_rect(Rect2(0, 0, LARGURA, PAREDE_TOPO), COR_PAREDE)
	draw_rect(Rect2(0, 0, LARGURA, 10), COR_PAREDE_TOPO)
	draw_rect(Rect2(0, PAREDE_TOPO - 4, LARGURA, 4), COR_RODAPE)
	# Porta da sala do servidor, com a placa de aviso.
	var porta := Rect2(LARGURA / 2.0 - 20, 14, 40, PAREDE_TOPO - 14)
	draw_rect(porta, COR_PORTA)
	draw_rect(porta, COR_RODAPE, false, 2.0)
	draw_rect(Rect2(porta.position + Vector2(12, 10), Vector2(16, 8)), COR_AVISO)
	draw_rect(Rect2(LARGURA / 2.0 + 12, 38, 3, 6), COR_AVISO) # maçaneta
	draw_rect(Rect2(0, 0, PAREDE, ALTURA), COR_PAREDE)
	draw_rect(Rect2(LARGURA - PAREDE, 0, PAREDE, ALTURA), COR_PAREDE)
	draw_rect(Rect2(0, ALTURA - PAREDE, LARGURA, PAREDE), COR_PAREDE_TOPO)
