class_name SonsEstacao
extends AudioStreamPlayer
## Sinais curtos sintetizados, separados da saída do shell.

enum Efeito { OBJETIVO, FALHA, RECUPERACAO, OPERACIONAL, TEMA }
const NOTAS := [[440.0], [220.0, 155.0], [330.0, 440.0], [440.0, 660.0, 880.0],
	[293.66, 369.99, 440.0, 440.0, 493.88, 440.0, 369.99, 329.63, 293.66, 293.66]]
const TAXA := 22050

var _sinais: Array[AudioStreamWAV] = []


func _ready() -> void:
	volume_db = -17.0
	for notas in NOTAS:
		_sinais.append(_sintetizar(notas))


func _exit_tree() -> void:
	stop()


func tocar(efeito: Efeito) -> void:
	if not Configuracoes.sons_ativos or _sinais.is_empty():
		return
	stream = _sinais[efeito]
	play()


static func _sintetizar(notas: Array) -> AudioStreamWAV:
	var amostras := int(TAXA * 0.095)
	var dados := PackedByteArray()
	dados.resize(amostras * notas.size() * 2)
	for nota in notas.size():
		for i in amostras:
			var ganho := minf(1.0, minf(i, amostras - 1 - i) / 165.0)
			var seno := sin(TAU * float(notas[nota]) * i / TAXA)
			dados.encode_s16((nota * amostras + i) * 2, int(seno * ganho * 23000.0))
	var som := AudioStreamWAV.new()
	som.format = AudioStreamWAV.FORMAT_16_BITS
	som.mix_rate = TAXA
	som.data = dados
	return som
