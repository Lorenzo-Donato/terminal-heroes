class_name Atualizacao
extends Node
## Pergunta ao GitHub qual é o release mais novo e avisa se ele é mais novo que este jogo (ADR 0012).
## Só no jogo exportado, uma vez por abertura, sem mandar nada além do pedido; sem internet, fica
## quieto. Quem atualiza é o instalador ("Atualizar Terminal Heroes"), nunca o jogo.

signal versao_nova(tag: String)

const ENDERECO := "https://api.github.com/repos/Lorenzo-Donato/terminal-heroes/releases/latest"

var _pedido: HTTPRequest


func verificar(atual: String) -> void:
	_pedido = HTTPRequest.new()
	_pedido.timeout = 10.0
	add_child(_pedido)
	_pedido.request_completed.connect(_respondeu.bind(atual))
	if _pedido.request(ENDERECO, PackedStringArray(["User-Agent: TerminalHeroes", "Accept: application/vnd.github+json"])) != OK:
		_pedido.queue_free()


func _respondeu(resultado: int, codigo: int, _cabecalhos: PackedStringArray, corpo: PackedByteArray, atual: String) -> void:
	_pedido.queue_free()
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200:
		return
	var tag := tag_da_resposta(corpo.get_string_from_utf8())
	if mais_nova(tag, atual):
		versao_nova.emit(tag)


## A tag_name do JSON de um release ("" se a resposta não tiver).
static func tag_da_resposta(texto: String) -> String:
	var json := JSON.new()
	if json.parse(texto) != OK:
		return ""
	var dados: Variant = json.data
	if dados is Dictionary and (dados as Dictionary).get("tag_name") is String:
		return dados["tag_name"]
	return ""


## A versão "v1.2.3" (ou "1.2.3") é mais nova que a atual? Compara número a número; uma tag que não
## é versão nunca é mais nova.
static func mais_nova(tag: String, atual: String) -> bool:
	var nova := _numeros(tag)
	var esta := _numeros(atual)
	if nova.is_empty() or esta.is_empty():
		return false
	for i in range(maxi(nova.size(), esta.size())):
		var a: int = nova[i] if i < nova.size() else 0
		var b: int = esta[i] if i < esta.size() else 0
		if a != b:
			return a > b
	return false


static func _numeros(versao: String) -> Array[int]:
	var partes: Array[int] = []
	for parte in versao.trim_prefix("v").get_slice("-", 0).split("."):
		if not parte.is_valid_int():
			return []
		partes.append(parte.to_int())
	return partes
