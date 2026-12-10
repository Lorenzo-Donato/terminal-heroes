class_name ModoSelecao
extends RefCounted
## Seleção só pelo teclado, como o copy mode do tmux (Ctrl+Shift+Espaço). Um cursor próprio anda
## pelo histórico inteiro sem mexer no shell: setas ou hjkl, 0 e $ (começo e fim da linha), g e G
## (topo e fim), PgUp/PgDn ou Ctrl+B/Ctrl+F (uma tela), Ctrl+U/Ctrl+D (meia tela). v ou Espaço
## começa a marcar; y ou Enter copia e sai; Esc desfaz a marca (ou sai, sem marca); q sai.
## Só lógica: a cada tecla devolve o que o terminal precisa fazer (rolar a vista, copiar, sair).

var ativo := false
## (coluna, linha no histórico).
var cursor := Vector2i.ZERO
var ancora := Vector2i.ZERO
var marcando := false
var colunas := 80
var total := 24
var deslocamento := 0
var visivel := 24


## Entra no modo com o cursor onde está o cursor do shell (ou na última linha visível).
func entrar(grade: Dictionary) -> void:
	atualizar(grade)
	var c: Dictionary = grade.get("cursor", {})
	var linha := int(c.get("linha", visivel - 1)) if c.get("visivel", false) else visivel - 1
	cursor = Vector2i(int(c.get("coluna", 0)), deslocamento + clampi(linha, 0, visivel - 1))
	marcando = false
	ativo = true


func sair() -> void:
	ativo = false
	marcando = false


## A grade nova chegou: o tamanho e a posição da vista podem ter mudado.
func atualizar(grade: Dictionary) -> void:
	colunas = maxi(1, int(grade.get("colunas", colunas)))
	var rolagem = grade.get("rolagem", {})
	if rolagem is Dictionary and not rolagem.is_empty():
		total = maxi(1, int(rolagem["total"]))
		deslocamento = int(rolagem["deslocamento"])
		visivel = maxi(1, int(rolagem["visivel"]))
	else:
		visivel = maxi(1, int(grade.get("linhas", visivel)))
		total = visivel
		deslocamento = 0
	cursor = Vector2i(clampi(cursor.x, 0, colunas - 1), clampi(cursor.y, 0, total - 1))


## Início e fim da marca, em ordem de leitura (só faz sentido com `marcando`).
func pontas() -> Array[Vector2i]:
	return GradeTerminal.ordenar(ancora, cursor)


## Trata uma tecla. Devolve {"rolar": n} para a vista acompanhar o cursor, {"copiar": [a, b]} para
## copiar (e sair), {"sair": true}, ou {} (só redesenhar). Toda tecla é do modo: nada vai ao shell.
func tecla(evento: InputEventKey) -> Dictionary:
	if not evento.pressed:
		return {}
	var acao := _acao_da_tecla(evento)
	match acao:
		"marcar":
			marcando = not marcando
			ancora = cursor
			return {}
		"copiar":
			var resultado := {"copiar": pontas() if marcando else [Vector2i(0, cursor.y), Vector2i(colunas - 1, cursor.y)]}
			sair()
			return resultado
		"esc":
			if marcando:
				marcando = false
				return {}
			sair()
			return {"sair": true}
		"sair":
			sair()
			return {"sair": true}
		"":
			return {}
	_mover(acao)
	return _manter_visivel()


func _acao_da_tecla(evento: InputEventKey) -> String:
	if evento.ctrl_pressed:
		return {KEY_B: "pagina_acima", KEY_F: "pagina_abaixo", KEY_U: "meia_acima", KEY_D: "meia_abaixo"}.get(evento.keycode, "")
	match evento.keycode:
		KEY_LEFT, KEY_H:
			return "esquerda"
		KEY_RIGHT, KEY_L:
			return "direita"
		KEY_UP, KEY_K:
			return "acima"
		KEY_DOWN, KEY_J:
			return "abaixo"
		KEY_HOME:
			return "inicio"
		KEY_END:
			return "fim_da_linha"
		KEY_PAGEUP:
			return "pagina_acima"
		KEY_PAGEDOWN:
			return "pagina_abaixo"
		KEY_V, KEY_SPACE:
			return "marcar"
		KEY_Y, KEY_ENTER, KEY_KP_ENTER:
			return "copiar"
		KEY_ESCAPE:
			return "esc"
		KEY_Q:
			return "sair"
		KEY_G:
			return "ultima" if evento.shift_pressed else "primeira"
	# Pelo caractere, que não depende do layout (no ABNT2 o $ é Shift+4, como no americano).
	match String.chr(evento.unicode) if evento.unicode > 0 else "":
		"0":
			return "inicio"
		"$":
			return "fim_da_linha"
	return ""


func _mover(acao: String) -> void:
	var meia := maxi(1, visivel / 2)
	var passo: Vector2i = {
		"esquerda": Vector2i(-1, 0), "direita": Vector2i(1, 0), "acima": Vector2i(0, -1), "abaixo": Vector2i(0, 1),
		"pagina_acima": Vector2i(0, -maxi(1, visivel - 1)), "pagina_abaixo": Vector2i(0, maxi(1, visivel - 1)),
		"meia_acima": Vector2i(0, -meia), "meia_abaixo": Vector2i(0, meia),
	}.get(acao, Vector2i.ZERO)
	cursor += passo
	match acao:
		"inicio":
			cursor.x = 0
		"fim_da_linha":
			cursor.x = colunas - 1
		"primeira":
			cursor = Vector2i(0, 0)
		"ultima":
			cursor = Vector2i(0, total - 1)
	cursor = Vector2i(clampi(cursor.x, 0, colunas - 1), clampi(cursor.y, 0, total - 1))


## Quanto a vista precisa rolar para o cursor continuar visível. Já conta a rolagem como feita,
## para a próxima tecla não esperar a grade nova.
func _manter_visivel() -> Dictionary:
	var linhas := 0
	if cursor.y < deslocamento:
		linhas = cursor.y - deslocamento
	elif cursor.y >= deslocamento + visivel:
		linhas = cursor.y - (deslocamento + visivel - 1)
	if linhas == 0:
		return {}
	deslocamento += linhas
	return {"rolar": linhas}
