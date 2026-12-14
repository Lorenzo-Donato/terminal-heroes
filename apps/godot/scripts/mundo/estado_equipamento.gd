class_name EstadoEquipamento
extends RefCounted
## Estado operacional, independente do progresso salvo da campanha.

enum Estado { DESCONHECIDO, INOPERANTE, DEGRADADO, EM_RECUPERACAO, OPERACIONAL }

const CORES := {
	Estado.DESCONHECIDO: Color("#9da7ae"),
	Estado.INOPERANTE: Color("#e0453a"),
	Estado.DEGRADADO: Color("#e9a650"),
	Estado.EM_RECUPERACAO: Color("#78b9cc"),
	Estado.OPERACIONAL: Color("#4fd36b"),
}

signal mudou(anterior: Estado, atual: Estado)

var identidade: StringName
var estado := Estado.DESCONHECIDO


func _init(id: StringName) -> void:
	identidade = id


func cor() -> Color:
	return CORES.get(estado, CORES[Estado.DESCONHECIDO])


func operacional() -> bool:
	return estado == Estado.OPERACIONAL


func inoperante() -> bool:
	return estado == Estado.INOPERANTE


func desconhecido() -> bool:
	return estado == Estado.DESCONHECIDO


## Depois de uma falha, duas leituras nominais confirmam a recuperação.
func observar(portadora: bool, nominal: bool) -> void:
	if not portadora:
		definir(Estado.INOPERANTE)
	elif not nominal:
		definir(Estado.DEGRADADO)
	elif estado in [Estado.INOPERANTE, Estado.DEGRADADO]:
		definir(Estado.EM_RECUPERACAO)
	else:
		definir(Estado.OPERACIONAL)


func definir(novo: Estado) -> void:
	if estado == novo:
		return
	var anterior := estado
	estado = novo
	mudou.emit(anterior, novo)
