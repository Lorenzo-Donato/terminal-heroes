class_name EstadoEquipamento
extends RefCounted
## Estado operacional, independente do progresso salvo da campanha.

enum Estado { DESCONHECIDO, INOPERANTE, DEGRADADO, EM_RECUPERACAO, OPERACIONAL }

signal mudou(anterior: Estado, atual: Estado)

var identidade: StringName
var estado := Estado.DESCONHECIDO


func _init(id: StringName) -> void:
	identidade = id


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
