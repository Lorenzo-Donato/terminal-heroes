class_name EstadoObjetivos
extends RefCounted
## Guarda a última observação confirmada de cada objetivo na bancada.

enum Situacao { DESCONHECIDO, PENDENTE, CUMPRIDO }

var _situacoes: Array[Situacao] = []


## Os objetivos que passam de pendentes a cumpridos geram reações. A leitura inicial
## estabelece o estado. Resultados inconclusivos preservam a última observação confirmada.
func atualizar(cumpridos: Array, observados: Array) -> Array[int]:
	if _situacoes.size() != cumpridos.size():
		_situacoes.resize(cumpridos.size())
		_situacoes.fill(Situacao.DESCONHECIDO)
	var novos: Array[int] = []
	for i in cumpridos.size():
		if not observados.is_empty() and not observados[i]:
			continue
		var atual := Situacao.CUMPRIDO if cumpridos[i] else Situacao.PENDENTE
		if _situacoes[i] == Situacao.PENDENTE and atual == Situacao.CUMPRIDO:
			novos.append(i)
		_situacoes[i] = atual
	return novos


func cumprido(indice: int) -> bool:
	return indice >= 0 and indice < _situacoes.size() and _situacoes[indice] == Situacao.CUMPRIDO


func limpar() -> void:
	_situacoes.clear()


## Confere a forma da resposta antes de alterar objetivos ou progresso.
static func validacao_valida(estado: Dictionary, quantidade: int) -> bool:
	var cumpridos: Variant = estado.get("objetivos")
	var completa: Variant = estado.get("completa")
	if not completa is bool or not _lista_booleana(cumpridos, quantidade):
		return false
	if completa and (quantidade == 0 or cumpridos.has(false) or estado.has("erro_checkpoint")
			or estado.get("checkpoint_pendente") == true):
		return false
	if not estado.has("observados"):
		return true
	var observados: Variant = estado["observados"]
	return _lista_booleana(observados, quantidade) and (not completa or not observados.has(false))


static func _lista_booleana(valores: Variant, quantidade: int) -> bool:
	return valores is Array and valores.size() == quantidade and valores.all(func(v: Variant) -> bool: return v is bool)
