class_name PaisagemSonora
extends Node
## Duas camadas independentes da voz de efeitos. Cada laço fecha em fase.
const TAXA := 16000
const ACORDES := [[110, 165, 220], [98, 147, 196], [130, 195, 260]]
var canais: Array[AudioStreamPlayer] = []
var transicao: Tween
var atual := -1


func _ready() -> void:
	if not Configuracoes.sons_ativos:
		return
	for acorde in ACORDES:
		var player := AudioStreamPlayer.new()
		player.volume_db = -70
		player.stream = _ambiente(acorde)
		add_child(player)
		canais.append(player)


func _ambiente(acorde: Array) -> AudioStreamWAV:
	var faixa := AudioStreamWAV.new()
	faixa.format = AudioStreamWAV.FORMAT_16_BITS
	faixa.mix_rate = TAXA
	faixa.loop_mode = AudioStreamWAV.LOOP_FORWARD
	faixa.loop_end = TAXA * 4
	var dados := PackedByteArray()
	dados.resize(faixa.loop_end * 2)
	for i in faixa.loop_end:
		var fase := TAU * i / TAXA
		var base := sin(fase * acorde[0]) * (0.6 + 0.25 * cos(fase * 0.25))
		var resposta := sin(fase * acorde[1]) * (0.4 - 0.3 * cos(fase * 0.25))
		var pulso := sin(fase * acorde[2]) * pow(0.5 + 0.5 * cos(fase), 6)
		dados.encode_s16(2 * i, int(9500 * (base + resposta + pulso)))
	faixa.data = dados
	return faixa


func mudar(indice: int) -> void:
	if canais.is_empty() or atual == indice:
		return
	if transicao != null:
		transicao.kill()
	atual = indice
	transicao = create_tween().set_parallel()
	for i in canais.size():
		var canal := canais[i]
		if i == indice and not canal.playing:
			canal.play()
		transicao.tween_property(canal, "volume_db", -24.0 if i == indice else -70.0, 0.8)
		if i != indice:
			transicao.tween_callback(canal.stop).set_delay(0.8)


func _exit_tree() -> void:
	for canal in canais:
		canal.stop()
