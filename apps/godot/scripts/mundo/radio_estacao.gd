class_name RadioEstacao
extends Node
## O indicador e o técnico reagem ao estado observado no laboratório.

signal evento(observacao: EventosMissao.Evento)

const ESTADO := EstadoEquipamento.Estado
const CORES := {
	ESTADO.DESCONHECIDO: Color("#9da7ae"),
	ESTADO.INOPERANTE: Objeto.LUZ_TRANCADO,
	ESTADO.DEGRADADO: Color("#e9a650"),
	ESTADO.EM_RECUPERACAO: Color("#78b9cc"),
	ESTADO.OPERACIONAL: Objeto.LUZ_LIBERADO,
}
const GATILHOS := {
	ESTADO.INOPERANTE: EventosMissao.Gatilho.RADIO_INDISPONIVEL,
	ESTADO.DEGRADADO: EventosMissao.Gatilho.RADIO_DEGRADADO,
	ESTADO.EM_RECUPERACAO: EventosMissao.Gatilho.RADIO_RECUPERANDO,
	ESTADO.OPERACIONAL: EventosMissao.Gatilho.RADIO_RESTAURADO,
}
const EFEITOS := {
	ESTADO.INOPERANTE: SonsEstacao.Efeito.FALHA,
	ESTADO.DEGRADADO: SonsEstacao.Efeito.FALHA,
	ESTADO.EM_RECUPERACAO: SonsEstacao.Efeito.RECUPERACAO,
	ESTADO.OPERACIONAL: SonsEstacao.Efeito.OPERACIONAL,
}

var observador := ObservadorRadio.new()
var sons := SonsEstacao.new()
var objeto: Objeto
var aviso: Aviso
var _vinheta: VinhetaRadio
var _mostrou_reparo := false
var _ultimo_confirmado := ESTADO.DESCONHECIDO


func _ready() -> void:
	add_child(observador)
	add_child(sons)
	observador.equipamento.mudou.connect(_ao_mudar)


func instalar(radio: Objeto) -> void:
	objeto = radio
	objeto.indicar(CORES[observador.equipamento.estado])


func instalar_interface(rotulo: Aviso) -> void:
	aviso = rotulo
	_vinheta = VinhetaRadio.new()
	aviso.get_parent().add_child(_vinheta)


func consultar() -> String:
	match observador.equipamento.estado:
		ESTADO.INOPERANTE:
			return Configuracoes.texto("Rádio da estação: sem sinal. Confira a frequência.", "Station radio: off air. Check the frequency.")
		ESTADO.DEGRADADO:
			return Configuracoes.texto("Rádio da estação: sinal fraco. Confira o restante de radio.conf.", "Station radio: weak signal. Check the remaining settings in radio.conf.")
		ESTADO.EM_RECUPERACAO:
			return Configuracoes.texto("Rádio da estação: recuperando o sinal. Aguardando nova leitura.", "Station radio: recovering. Waiting for a second reading.")
		ESTADO.OPERACIONAL:
			return Configuracoes.texto("Rádio da estação: operacional em 147.30 MHz.", "Station radio: operational on 147.30 MHz.")
	return Configuracoes.texto("Rádio da estação: estado desconhecido. Aguardando uma leitura.", "Station radio: status unknown. Waiting for a reading.")


func acompanhar(terminal: TerminalVivo) -> void:
	observador.acompanhar(terminal)


func avisar(texto: String) -> void:
	if _vinheta == null or not _vinheta.visible:
		aviso.avisar(texto)


func _ao_mudar(_anterior: int, atual: int) -> void:
	if objeto != null:
		objeto.indicar(CORES[atual])
	if atual != ESTADO.OPERACIONAL and _vinheta != null and _vinheta.visible:
		_vinheta.hide()
	if aviso != null:
		aviso.limpar()
	if atual == ESTADO.DESCONHECIDO:
		return
	var anterior := _ultimo_confirmado
	_ultimo_confirmado = atual
	if anterior == ESTADO.DESCONHECIDO or anterior == atual:
		return
	sons.tocar(EFEITOS[atual])
	if atual == ESTADO.OPERACIONAL and not _mostrou_reparo and _vinheta != null:
		_mostrou_reparo = true
		_vinheta.mostrar()
	evento.emit(EventosMissao.Evento.new(ObservadorRadio.MISSAO, GATILHOS[atual]))
