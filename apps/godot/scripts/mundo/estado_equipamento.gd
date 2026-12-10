class_name EstadoEquipamento
extends RefCounted
## Estado operacional, independente do progresso salvo da campanha.

enum Estado { DESCONHECIDO, INDISPONIVEL, OPERACIONAL }

signal mudou(anterior: Estado, atual: Estado)

var identidade: StringName
var estado := Estado.DESCONHECIDO


func _init(id: StringName) -> void:
	identidade = id


func definir(novo: Estado) -> void:
	if estado == novo:
		return
	var anterior := estado
	estado = novo
	mudou.emit(anterior, novo)
