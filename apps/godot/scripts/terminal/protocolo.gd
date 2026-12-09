class_name ProtocoloLabd
extends RefCounted
## Mensagens do protocolo local com o labd (docs/arquitetura/protocolo.md): JSON, uma por linha.
## Funções puras, sem estado: fáceis de testar sem labd e sem janela.

const VERSAO := 1
const MAXIMO_ROLAGEM := 10000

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


static func abrir_sessao(missao: String, colunas: int, linhas: int) -> Dictionary:
	return {"tipo": "abrir_sessao", "missao": missao, "colunas": colunas, "linhas": linhas}


## Pede ao labd que confira os objetivos da missão no laboratório (M5).
static func validar(missao: String) -> Dictionary:
	return {"tipo": "validar", "missao": missao}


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


## Atalhos do próprio terminal, que não vão ao programa: Shift+PageUp/PageDown rolam uma tela
## do histórico, Shift+Home vai ao topo e Shift+End volta ao fim. Devolve {} para as outras teclas.
static func rolagem_do_atalho(sessao: int, evento: InputEventKey, linhas_tela: int) -> Dictionary:
	if not evento.pressed or not evento.shift_pressed or evento.ctrl_pressed or evento.alt_pressed:
		return {}
	var pagina := maxi(1, linhas_tela - 1)
	match evento.keycode:
		KEY_PAGEUP:
			return rolar(sessao, -pagina)
		KEY_PAGEDOWN:
			return rolar(sessao, pagina)
		KEY_HOME:
			return rolar(sessao, -MAXIMO_ROLAGEM)
		KEY_END:
			return rolar_ao_fim(sessao)
	return {}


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
	if evento.ctrl_pressed and evento.alt_pressed and evento.unicode >= 32:
		return {"tipo": "teclar", "sessao": sessao, "texto": String.chr(evento.unicode)}
	if (evento.ctrl_pressed or evento.alt_pressed) and evento.keycode >= KEY_A and evento.keycode <= KEY_Z:
		var letra := String.chr(evento.keycode).to_lower()
		return {"tipo": "teclar", "sessao": sessao, "tecla": letra, "modificadores": mods}
	if evento.unicode >= 32:
		return {"tipo": "teclar", "sessao": sessao, "texto": String.chr(evento.unicode)}
	return {}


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
