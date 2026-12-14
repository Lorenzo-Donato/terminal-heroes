class_name RadioEstacao
extends Node
## O indicador e o técnico reagem ao estado observado no laboratório.

signal evento(observacao: EventosMissao.Evento)

const MISSAO := ObservadorRadio.MISSAO
const ESTADO := EstadoEquipamento.Estado
const CORES := EstadoEquipamento.CORES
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
			return CatalogoIdiomas.localizar("Rádio da estação: sem sinal. Confira a frequência.")
		ESTADO.DEGRADADO:
			return CatalogoIdiomas.localizar("Rádio da estação: sinal fraco. Confira o restante de radio.conf.")
		ESTADO.EM_RECUPERACAO:
			return CatalogoIdiomas.localizar("Rádio da estação: recuperando o sinal. Aguardando nova leitura.")
		ESTADO.OPERACIONAL:
			return CatalogoIdiomas.localizar("Rádio da estação: operacional em 147.30 MHz.")
	return CatalogoIdiomas.localizar("Rádio da estação: estado desconhecido. Aguardando uma leitura.")


func orientar(concluida: bool, atual: String) -> String:
	if concluida:
		return consultar() + "\n" + GuiaRadio.conclusao()
	if atual == ObservadorRadio.MISSAO:
		return consultar() + "\n" + GuiaRadio.briefing()
	return consultar()


func acompanhar(terminal: TerminalVivo) -> void:
	observador.acompanhar(terminal)


func preparando(ativo: bool) -> void:
	observador.preparando(ativo)


func tocar_objetivo() -> void:
	sons.tocar(SonsEstacao.Efeito.OBJETIVO)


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
