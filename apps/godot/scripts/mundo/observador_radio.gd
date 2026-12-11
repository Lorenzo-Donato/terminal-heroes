class_name ObservadorRadio
extends Node
## A mesma validação observa o rádio com ou sem PTY. Consultas sem sessão não abrem laboratórios.

const MISSAO := "silent-radio"
const IDENTIDADE := &"radio-estacao"
const OBJETIVO_CONFIG := 3
const INTERVALO := 1.0
const INTERVALO_SEM_PTY := 3.0
const PRAZO_LEITURA := 10.0
const ESTADO := EstadoEquipamento.Estado

var equipamento := EstadoEquipamento.new(IDENTIDADE)
var _terminal: TerminalVivo
var _cliente: ClienteLabd
var _ativo := false
var _reiniciando := false
var _ate_conferir := INTERVALO
var _sem_leitura := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func conectar(cliente: ClienteLabd, observar: bool) -> void:
	_cliente = cliente
	_ativo = observar
	cliente.mensagem_recebida.connect(_ao_receber)
	cliente.desconectado.connect(_ao_falhar)


func acompanhar(terminal: TerminalVivo) -> void:
	var alvo := terminal if terminal != null and terminal.missao == MISSAO else null
	if alvo == _terminal:
		return
	if _terminal != null:
		_terminal.validacao.disconnect(_ao_validar)
		_terminal.falha.disconnect(_ao_falhar)
	_terminal = alvo
	if _terminal != null:
		_ativo = true
		_terminal.validacao.connect(_ao_validar)
		_terminal.falha.connect(_ao_falhar)


func preparando(reiniciando: bool) -> void:
	_reiniciando = reiniciando
	if reiniciando:
		_invalidar()


func _process(delta: float) -> void:
	if not _ativo or _reiniciando:
		return
	_sem_leitura += delta
	if _sem_leitura >= PRAZO_LEITURA:
		equipamento.definir(ESTADO.DESCONHECIDO)
	_ate_conferir -= delta
	if _ate_conferir > 0:
		return
	_ate_conferir = INTERVALO if _tem_pty() else INTERVALO_SEM_PTY
	if _tem_pty():
		_terminal.validar()
	elif _cliente != null and _cliente.conectado():
		_cliente.enviar(ProtocoloLabd.validar(MISSAO))


func _tem_pty() -> bool:
	return _terminal != null and _terminal.sessao > 0


func _ao_receber(resposta: Dictionary) -> void:
	if not _tem_pty() and resposta.get("tipo") == "validacao" and not resposta.has("sessao"):
		_observar(resposta)


func _ao_validar(resposta: Dictionary) -> void:
	if _tem_pty() and resposta.get("sessao") == _terminal.sessao:
		_observar(resposta)


func _observar(resposta: Dictionary) -> void:
	if not _ativo or _reiniciando or resposta.get("missao") != MISSAO:
		return
	var config: Variant = _configuracao_nominal(resposta)
	var sondas: Variant = resposta.get("sondas")
	var portadora: Variant = config
	if resposta.has("sondas"):
		portadora = sondas.get("portadora") if sondas is Dictionary else null
	if not config is bool or not portadora is bool:
		_invalidar()
		return
	_sem_leitura = 0.0
	equipamento.observar(portadora, config)


func _configuracao_nominal(resposta: Dictionary) -> Variant:
	var observados: Variant = resposta.get("observados")
	var objetivos: Variant = resposta.get("objetivos")
	if not observados is Array or not objetivos is Array:
		return null
	if observados.size() <= OBJETIVO_CONFIG or objetivos.size() <= OBJETIVO_CONFIG:
		return null
	return objetivos[OBJETIVO_CONFIG] if observados[OBJETIVO_CONFIG] == true else null


func _ao_falhar(_motivo: String) -> void:
	_reiniciando = false
	_invalidar()


func _invalidar() -> void:
	_ate_conferir = INTERVALO
	_sem_leitura = 0.0
	equipamento.definir(ESTADO.DESCONHECIDO)
