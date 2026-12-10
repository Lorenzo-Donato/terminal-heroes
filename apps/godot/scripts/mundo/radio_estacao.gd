class_name RadioEstacao
extends Node
## Representação do rádio da estação e reações às observações do laboratório.

signal evento(observacao: EventosMissao.Evento)

const ESTADO := EstadoEquipamento.Estado
const CORES := {
	ESTADO.DESCONHECIDO: Color("#9da7ae"),
	ESTADO.INDISPONIVEL: Objeto.LUZ_TRANCADO,
	ESTADO.OPERACIONAL: Objeto.LUZ_LIBERADO,
}
const MENSAGENS := {
	ESTADO.DESCONHECIDO: "Rádio da estação: estado desconhecido. Aguardando uma leitura da sessão de comunicação.",
	ESTADO.INDISPONIVEL: "Rádio da estação: sem sinal. Confira a frequência no terminal.",
	ESTADO.OPERACIONAL: "Rádio da estação: operacional em 147.30 MHz.",
}

var observador := ObservadorRadio.new()
var objeto: Objeto
var aviso: Aviso
var _ultimo_confirmado := ESTADO.DESCONHECIDO


func _ready() -> void:
	add_child(observador)
	observador.equipamento.mudou.connect(_ao_mudar)


func instalar(radio: Objeto) -> void:
	objeto = radio
	objeto.indicar(CORES[observador.equipamento.estado])


func consultar() -> String:
	return MENSAGENS[observador.equipamento.estado]


func acompanhar(terminal: TerminalVivo) -> void:
	observador.acompanhar(terminal)


func avisar(texto: String) -> void:
	aviso.avisar(texto)


func _ao_mudar(_anterior: int, atual: int) -> void:
	if objeto != null:
		objeto.indicar(CORES[atual])
	if aviso != null:
		aviso.limpar()
	if atual == ESTADO.DESCONHECIDO:
		return
	var anterior := _ultimo_confirmado
	_ultimo_confirmado = atual
	if anterior != ESTADO.DESCONHECIDO and anterior != atual:
		var gatilho := EventosMissao.Gatilho
		var momento := gatilho.RADIO_RESTAURADO if atual == ESTADO.OPERACIONAL else gatilho.RADIO_INDISPONIVEL
		evento.emit(EventosMissao.Evento.new(ObservadorRadio.MISSAO, momento))
