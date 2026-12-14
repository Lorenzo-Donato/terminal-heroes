class_name RenderTerminal
extends RefCounted
## Apresentação e métricas da grade de células desenhada por TerminalVivo.

const TEMAS := {
	false: {"fundo": Color("#0c1612"), "texto": Color("#d5e9c2"), "cursor": Color("#85c78a"),
		"selecao": Color(0.52, 0.78, 0.54, 0.35), "destaque": Color(0.95, 0.78, 0.3, 0.45)},
	true: {"fundo": Color("#000000"), "texto": Color("#f4fff0"), "cursor": Color("#b8ffb0"),
		"selecao": Color(0.6, 0.9, 1.0, 0.45), "destaque": Color(1.0, 0.85, 0.2, 0.6)},
}
const COR_AVISO := Color("#e07a6e")
const NEGRITO := 1
const SUBLINHADO := 8
const INVERSO := 16
const MARGEM := 6.0
const ALTURA_STATUS := 19.0

var fonte: Font
var fonte_negrito: Font
var tamanho_fonte := AtalhosTerminal.FONTE_PADRAO
var celula := Vector2(7, 14)
var ascendente := 11.0
## A fonte avança exatamente uma célula por caractere ASCII: um trecho ASCII sai num draw_string só.
var avanco_exato := false


func _init() -> void:
	fonte = _fonte_mono(400)
	fonte_negrito = _fonte_mono(700)
	medir(tamanho_fonte)


static func _fonte_mono(peso: int) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "Menlo", "Consolas", "monospace"])
	f.font_weight = peso
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	return f


func medir(tamanho: int) -> void:
	tamanho_fonte = tamanho
	var largura := fonte.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte).x
	celula = Vector2(ceilf(largura), ceilf(fonte.get_height(tamanho_fonte)))
	ascendente = fonte.get_ascent(tamanho_fonte)
	var amostra := fonte.get_string_size("Mi_W.@", HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte).x
	avanco_exato = is_equal_approx(amostra, celula.x * 6.0)


func desenhar_linha(alvo: CanvasItem, grade: Dictionary, indice: int, cores: Dictionary) -> void:
	var conteudo: Array = grade.get("conteudo", [])
	if indice >= conteudo.size():
		return
	for trecho in conteudo[indice]:
		desenhar_trecho(alvo, trecho, cores)


func desenhar_trecho(alvo: CanvasItem, trecho: Dictionary, cores: Dictionary) -> void:
	var estilo := int(trecho.get("e", 0))
	var frente := ProtocoloLabd.cor(trecho.get("f"), cores["texto"])
	var fundo := ProtocoloLabd.cor(trecho.get("b"), cores["fundo"])
	if estilo & INVERSO:
		var troca := frente
		frente = fundo
		fundo = troca
	var largura := int(trecho.get("l", 1))
	var texto := str(trecho.get("t", ""))
	var origem := Vector2(int(trecho.get("c", 0)) * celula.x, 0)
	var extensao := Vector2(texto.length() * largura * celula.x, celula.y)
	if fundo != cores["fundo"]:
		alvo.draw_rect(Rect2(origem, extensao), fundo)
	var f := fonte_negrito if estilo & NEGRITO else fonte
	if largura == 1 and avanco_exato and so_ascii(texto):
		alvo.draw_string(f, origem + Vector2(0, ascendente), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte, frente)
	else:
		for i in texto.length():
			var posicao := origem + Vector2(i * largura * celula.x, ascendente)
			alvo.draw_string(f, posicao, texto[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte, frente)
	if estilo & SUBLINHADO:
		var y := origem.y + celula.y - 1
		alvo.draw_line(Vector2(origem.x, y), Vector2(origem.x + extensao.x, y), frente)


static func so_ascii(texto: String) -> bool:
	for i in texto.length():
		if texto.unicode_at(i) > 126:
			return false
	return true


func desenhar_cursor(alvo: CanvasItem, grade: Dictionary, estilo: String, cores: Dictionary, estado: Dictionary) -> void:
	var cursor: Dictionary = grade.get("cursor", {})
	if cursor.is_empty() or not cursor.get("visivel", false):
		return
	var origem := Vector2(int(cursor["coluna"]) * celula.x, int(cursor["linha"]) * celula.y)
	var cor: Color = cores["cursor"]
	if not estado.get("foco", false):
		alvo.draw_rect(Rect2(origem, celula), Color(cor, 0.6), false, 1.0) # sem foco: só o contorno
		return
	if not estado.get("aceso", true):
		return
	match estilo:
		"barra":
			alvo.draw_rect(Rect2(origem, Vector2(2, celula.y)), cor)
		"sublinhado":
			alvo.draw_rect(Rect2(origem + Vector2(0, celula.y - 2), Vector2(celula.x, 2)), cor)
		_:
			alvo.draw_rect(Rect2(origem, celula), Color(cor, 0.7))


func desenhar_modo(alvo: CanvasItem, grade: Dictionary, modo: ModoSelecao, cores: Dictionary) -> void:
	var topo := GradeTerminal.deslocamento(grade)
	if modo.marcando:
		var pontas := modo.pontas()
		desenhar_intervalo(alvo, grade, pontas[0], pontas[1], cores["selecao"])
	var origem := Vector2(modo.cursor.x * celula.x, (modo.cursor.y - topo) * celula.y)
	alvo.draw_rect(Rect2(origem, celula), cores["destaque"])
	alvo.draw_rect(Rect2(origem, celula), cores["cursor"], false, 1.0)


func desenhar_achado(alvo: CanvasItem, grade: Dictionary, achado: Dictionary, cores: Dictionary) -> void:
	if achado.is_empty():
		return
	var linha := int(achado["linha"]) - GradeTerminal.deslocamento(grade)
	if linha < 0 or linha >= grade.get("conteudo", []).size():
		return
	var origem := Vector2(int(achado["coluna"]) * celula.x, linha * celula.y)
	alvo.draw_rect(Rect2(origem, Vector2(int(achado["comprimento"]) * celula.x, celula.y)), cores["destaque"])


## Pinta as células entre duas posições (coluna, linha no histórico) que estão na tela.
func desenhar_intervalo(alvo: CanvasItem, grade: Dictionary, a: Vector2i, b: Vector2i, cor: Color) -> void:
	var pontas := GradeTerminal.ordenar(a, b)
	var colunas := int(grade.get("colunas", 0))
	var topo := GradeTerminal.deslocamento(grade)
	var visiveis: int = grade.get("conteudo", []).size()
	for absoluta in range(maxi(pontas[0].y, topo), mini(pontas[1].y, topo + visiveis - 1) + 1):
		var de := pontas[0].x if absoluta == pontas[0].y else 0
		var ate := pontas[1].x if absoluta == pontas[1].y else colunas - 1
		var origem := Vector2(de * celula.x, (absoluta - topo) * celula.y)
		alvo.draw_rect(Rect2(origem, Vector2((ate - de + 1) * celula.x, celula.y)), cor)


## Barra fina à direita enquanto a vista está no histórico: mostra onde se está.
func desenhar_barra(alvo: CanvasItem, grade: Dictionary, origem_y: float, tamanho: Vector2, cores: Dictionary) -> void:
	if GradeTerminal.no_fim(grade):
		return
	var rolagem: Dictionary = grade["rolagem"]
	var total := maxf(1.0, float(rolagem["total"]))
	var altura_grade := tamanho.y - origem_y - ALTURA_STATUS
	var altura := maxf(celula.y, altura_grade * float(rolagem["visivel"]) / total)
	var y := origem_y + (altura_grade - altura) * float(rolagem["deslocamento"]) / maxf(1.0, total - float(rolagem["visivel"]))
	alvo.draw_rect(Rect2(tamanho.x - 4, y, 3, altura), Color(cores["cursor"], 0.5))


static func texto_aviso(grade: Dictionary, aviso: String, modo_ativo: bool, nova_saida: bool) -> String:
	if not aviso.is_empty():
		return "labd: " + aviso
	if modo_ativo:
		return CatalogoIdiomas.localizar("SELEÇÃO  setas/hjkl movem · v marca · y copia · Esc sai")
	if nova_saida:
		return CatalogoIdiomas.localizar("↓ nova saída abaixo · Shift+End volta ao fim")
	if not GradeTerminal.no_fim(grade):
		return CatalogoIdiomas.localizar("histórico · Shift+End volta ao fim")
	return ""


## Avisos do emulador, sempre fora da saída do shell: uma faixa embaixo, com fundo próprio.
func desenhar_avisos(alvo: CanvasItem, tamanho: Vector2, etiqueta: String, destaque_erro: bool, cores: Dictionary) -> void:
	if etiqueta.is_empty():
		return
	var topo := tamanho.y - ALTURA_STATUS
	alvo.draw_rect(Rect2(0, topo, tamanho.x, ALTURA_STATUS), cores["fundo"])
	alvo.draw_multiline_string(fonte, Vector2(4, topo + fonte.get_ascent(8)), etiqueta,
		HORIZONTAL_ALIGNMENT_LEFT, tamanho.x - 8, 8, 2, COR_AVISO if destaque_erro else cores["cursor"])


func desenhar_referencia(alvo: CanvasItem, tamanho: Vector2, cores: Dictionary) -> void:
	var itens: Array = AtalhosTerminal.referencia()
	# Cabe na altura do terminal acoplado: a letra encolhe antes de a lista sair da caixa.
	var tam := clampi(int((tamanho.y - 16.0) / (itens.size() + 1) / 1.3), 7, maxi(7, tamanho_fonte - 1))
	var altura_linha := fonte.get_height(tam) + 1.0
	var caixa := Rect2(Vector2(4, 4), Vector2(tamanho.x - 8.0, minf(tamanho.y - 8.0, (itens.size() + 1) * altura_linha + 10.0)))
	alvo.draw_rect(caixa, cores["fundo"])
	alvo.draw_rect(caixa, cores["cursor"], false, 1.0)
	var y := caixa.position.y + 4.0 + fonte.get_ascent(tam)
	alvo.draw_string(fonte_negrito, Vector2(caixa.position.x + 8, y), CatalogoIdiomas.localizar("Atalhos do terminal (qualquer tecla fecha)"),
		HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cores["cursor"])
	var coluna := caixa.position.x + minf(caixa.size.x * 0.42, 230.0)
	for item in itens:
		y += altura_linha
		alvo.draw_string(fonte_negrito, Vector2(caixa.position.x + 8, y), item[0], HORIZONTAL_ALIGNMENT_LEFT, coluna - caixa.position.x - 12, tam, cores["texto"])
		alvo.draw_string(fonte, Vector2(coluna, y), item[1], HORIZONTAL_ALIGNMENT_LEFT, caixa.end.x - coluna - 8, tam, cores["texto"])
