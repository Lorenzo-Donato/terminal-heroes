class_name ProtocoloLabd
extends RefCounted
## Mensagens do protocolo local com o labd (docs/arquitetura/protocolo.md): JSON, uma por linha.
## Funções puras, sem estado: fáceis de testar sem labd e sem janela.

const VERSAO := 1
const MAXIMO_ROLAGEM := 10000
const MAXIMO_BUSCA := 256

## Ctrl com símbolo: o nome que o labd traduz como o xterm (Ctrl+_ desfaz no Readline, Ctrl+Espaço
## marca, Ctrl+\\ é o SIGQUIT, Ctrl+] o escape do telnet).
const SIMBOLOS_COM_CTRL := {
	KEY_SPACE: "Space", KEY_BRACKETLEFT: "[", KEY_BACKSLASH: "\\", KEY_BRACKETRIGHT: "]", KEY_SLASH: "/",
}

## Teclas especiais pelo nome que o labd entende; o labd decide os bytes (ADR 0003).
const TECLAS := {
	KEY_ENTER: "Enter", KEY_KP_ENTER: "Enter", KEY_BACKSPACE: "Backspace", KEY_TAB: "Tab",
	KEY_ESCAPE: "Escape", KEY_UP: "Up", KEY_DOWN: "Down", KEY_LEFT: "Left", KEY_RIGHT: "Right",
	KEY_HOME: "Home", KEY_END: "End", KEY_INSERT: "Insert", KEY_DELETE: "Delete",
	KEY_PAGEUP: "PageUp", KEY_PAGEDOWN: "PageDown", KEY_F1: "F1", KEY_F2: "F2", KEY_F3: "F3",
	KEY_F4: "F4", KEY_F5: "F5", KEY_F6: "F6", KEY_F7: "F7", KEY_F8: "F8", KEY_F9: "F9",
	KEY_F10: "F10", KEY_F11: "F11", KEY_F12: "F12",
}


static func ola() -> Dictionary:
	return {"tipo": "ola", "versao": VERSAO}


static func encerrar() -> Dictionary:
	return {"tipo": "encerrar"}


static func abrir_sessao(missao: String, colunas: int, linhas: int, terminal := "") -> Dictionary:
	var pedido := {"tipo": "abrir_sessao", "missao": missao, "colunas": colunas, "linhas": linhas}
	if not terminal.is_empty():
		pedido["terminal"] = terminal
	return pedido


## Pede ao labd que confira os objetivos da missão no laboratório (M5).
static func validar(missao: String, sessao := 0) -> Dictionary:
	var pedido := {"tipo": "validar", "missao": missao}
	if sessao > 0:
		pedido["sessao"] = sessao
	return pedido


## Pede ao labd que volte o laboratório da missão ao estado inicial (fecha as sessões dela).
static func reiniciar(missao: String) -> Dictionary:
	return {"tipo": "reiniciar", "missao": missao}


static func redimensionar(sessao: int, colunas: int, linhas: int) -> Dictionary:
	return {"tipo": "redimensionar", "sessao": sessao, "colunas": colunas, "linhas": linhas}


static func colar(sessao: int, texto: String) -> Dictionary:
	return {"tipo": "colar", "sessao": sessao, "texto": texto}


## linhas < 0 sobe no histórico, > 0 desce. O labd limita a 10.000 linhas por pedido.
static func rolar(sessao: int, linhas: int) -> Dictionary:
	return {"tipo": "rolar", "sessao": sessao, "linhas": clampi(linhas, -MAXIMO_ROLAGEM, MAXIMO_ROLAGEM)}


static func rolar_ao_fim(sessao: int) -> Dictionary:
	return {"tipo": "rolar", "sessao": sessao, "fim": true}


## Procura no histórico; a resposta "busca" traz a ocorrência selecionada. para_cima: para o
## conteúdo mais antigo (Enter na barra de busca).
static func buscar(sessao: int, texto: String, para_cima := true) -> Dictionary:
	return {"tipo": "buscar", "sessao": sessao, "texto": texto.left(MAXIMO_BUSCA), "para_cima": para_cima}


## Pede o texto das linhas [de, ate] do histórico (para copiar além da tela).
static func trecho(sessao: int, de: int, ate: int) -> Dictionary:
	return {"tipo": "trecho", "sessao": sessao, "de": maxi(0, de), "ate": maxi(0, ate)}


static func simples(tipo: String, sessao: int) -> Dictionary:
	return {"tipo": tipo, "sessao": sessao}


static func modificadores(evento: InputEventKey) -> Array:
	var mods := []
	if evento.ctrl_pressed:
		mods.append("ctrl")
	if evento.alt_pressed:
		mods.append("alt")
	if evento.shift_pressed:
		mods.append("shift")
	return mods


## Converte um evento de teclado num pedido "teclar", ou {} se a tecla não vai ao terminal.
static func teclar(sessao: int, evento: InputEventKey) -> Dictionary:
	if not evento.pressed:
		return {}
	var mods := modificadores(evento)
	if TECLAS.has(evento.keycode):
		return {"tipo": "teclar", "sessao": sessao, "tecla": TECLAS[evento.keycode], "modificadores": mods}
	# AltGr chega como Ctrl+Alt (Windows): no ABNT2, AltGr+Q é "/" e AltGr+E é "°". Com caractere
	# para imprimir, vale o caractere, não o atalho.
	if evento.alt_pressed and evento.unicode >= 32 and (evento.ctrl_pressed or evento.unicode in [47, 63, 124, 92]):
		# Alguns layouts entregam AltGr como Alt simples para /, ?, | e barra invertida.
		return {"tipo": "teclar", "sessao": sessao, "texto": String.chr(evento.unicode)}
	var simbolo := _simbolo_com_ctrl(evento)
	if not simbolo.is_empty():
		return {"tipo": "teclar", "sessao": sessao, "tecla": simbolo, "modificadores": mods}
	if (evento.ctrl_pressed or evento.alt_pressed) and evento.keycode >= KEY_A and evento.keycode <= KEY_Z:
		var letra := String.chr(evento.keycode).to_lower()
		return {"tipo": "teclar", "sessao": sessao, "tecla": letra, "modificadores": mods}
	if evento.unicode >= 32:
		return {"tipo": "teclar", "sessao": sessao, "texto": String.chr(evento.unicode)}
	return {}


static func _simbolo_com_ctrl(evento: InputEventKey) -> String:
	if not evento.ctrl_pressed or evento.alt_pressed:
		return ""
	if evento.shift_pressed and evento.keycode == KEY_MINUS:
		return "_"
	if evento.shift_pressed and evento.keycode == KEY_6:
		return "^"
	if evento.shift_pressed and evento.keycode == KEY_2:
		return "@"
	return SIMBOLOS_COM_CTRL.get(evento.keycode, "")


static func codificar(mensagem: Dictionary) -> String:
	return JSON.stringify(mensagem) + "\n"


## Devolve o dicionário da linha, ou {} se a linha não for um objeto JSON.
static func decodificar(linha: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(linha) != OK:
		return {}
	return json.data if json.data is Dictionary else {}


static func cor(hex, padrao: Color) -> Color:
	return Color.html(hex) if hex is String and Color.html_is_valid(hex) else padrao
