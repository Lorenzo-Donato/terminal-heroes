class_name ObservadorRadio
extends Node
## Acompanha o objetivo da frequência enquanto a sessão do rádio estiver disponível.

const MISSAO := "silent-radio"
const IDENTIDADE := &"radio-estacao"
const OBJETIVO_FREQUENCIA := 3 # o quarto objetivo de silent-radio.json
const INTERVALO := 1.0

var equipamento := EstadoEquipamento.new(IDENTIDADE)
var _terminal: TerminalVivo
var _ate_conferir := INTERVALO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func acompanhar(terminal: TerminalVivo) -> void:
	var alvo := terminal if terminal != null and terminal.missao == MISSAO else null
	if alvo == _terminal:
		return
	if _terminal != null:
		_terminal.validacao.disconnect(_ao_validar)
		_terminal.falha.disconnect(_ao_falhar)
		_terminal.sessao_encerrada.disconnect(_ao_encerrar)
		_terminal.reinicio_solicitado.disconnect(_invalidar)
	_terminal = alvo
	_invalidar()
	if _terminal != null:
		_terminal.validacao.connect(_ao_validar)
		_terminal.falha.connect(_ao_falhar)
		_terminal.sessao_encerrada.connect(_ao_encerrar)
		_terminal.reinicio_solicitado.connect(_invalidar)


func _process(delta: float) -> void:
	if _terminal == null or _terminal.sessao <= 0:
		return
	_ate_conferir -= delta
	if _ate_conferir <= 0.0:
		_ate_conferir = INTERVALO
		_terminal.validar()


func _ao_validar(resposta: Dictionary) -> void:
	if str(resposta.get("missao", "")) != MISSAO:
		return
	var sessao := int(resposta.get("sessao", 0))
	if sessao != _terminal.sessao or sessao <= 0:
		return
	var observados = resposta.get("observados", [])
	var objetivos = resposta.get("objetivos", [])
	if not observados is Array or not objetivos is Array:
		_invalidar()
		return
	if observados.size() <= OBJETIVO_FREQUENCIA or objetivos.size() <= OBJETIVO_FREQUENCIA:
		_invalidar()
		return
	if observados[OBJETIVO_FREQUENCIA] != true or not objetivos[OBJETIVO_FREQUENCIA] is bool:
		_invalidar()
		return
	var novo := EstadoEquipamento.Estado.OPERACIONAL if objetivos[OBJETIVO_FREQUENCIA] else EstadoEquipamento.Estado.INDISPONIVEL
	equipamento.definir(novo)


func _ao_encerrar(_codigo: int) -> void:
	_invalidar()


func _ao_falhar(_motivo: String) -> void:
	_invalidar()


func _invalidar() -> void:
	_ate_conferir = INTERVALO
	equipamento.definir(EstadoEquipamento.Estado.DESCONHECIDO)
