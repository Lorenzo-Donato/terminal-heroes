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
