class_name PenguinBrain
extends RefCounted
## Uma instância por estação. As bancadas preservam o PTY e compartilham o estudo
## da missão. Os parceiros só podem consultar a validação do laboratório atribuído.
signal disponivel(missao: String)
signal confirmada(estado: Dictionary)
signal mudou(missao: String, objetivos: Array, sondas: Dictionary)
signal expirou(missao: String)

const PARCEIROS := {
	"Kernel": PrimeirosPassos.MISSAO, "Orin": Campanha.IDENTIDADE,
	"Mira": Campanha.MANUAL, "Nix": "home-for-everything",
	"Pax": "before-the-storm", "Iris": Campanha.RADIO, "Sudo": Campanha.PORTA,
	"Aurora": Campanha.REVISAO, "Clank": Campanha.SINAIS,
	"Sol": Campanha.VIGIA, "Bruma": Campanha.VIGIA, "TUX-01": Campanha.LINUX,
}
const INTERVALOS := {Campanha.VIGIA: 4.0, Campanha.PULSO: 4.0}
const APOS_COMANDO := 0.4


class Bancada:
	var terminal: TerminalVivo
	var contexto: Dictionary = {}
	var estudo: ContextoPedagogico
	var troca_pendente := ""
	var sessao := -1
	var validar_em := -1.0
	var sem_leitura := 0.0

	func aberta() -> bool:
		return is_instance_valid(terminal) and sessao >= 0 and terminal.sessao == sessao


var bancadas: Dictionary[String, Bancada] = {}
var _estudos: Dictionary[String, ContextoPedagogico] = {}
var _leituras := {}


func estudo(id: String) -> ContextoPedagogico:
	if not _estudos.has(id):
		_estudos[id] = ContextoPedagogico.new(id)
	return _estudos[id]


func registrar(t: TerminalVivo) -> Bancada:
	var b := Bancada.new()
	b.terminal = t
	b.estudo = estudo(t.missao)
	bancadas[t.identidade] = b
	t.falha.connect(_falhar.bind(b))
	t.comando_enviado.connect(func() -> void: b.validar_em = APOS_COMANDO)
	return b


func _falhar(_motivo: String, b: Bancada) -> void:
	if b.aberta() and bancadas.get(b.terminal.identidade) == b:
		esquecer(b.estudo.missao)
		expirou.emit(b.estudo.missao)


func abrir(b: Bancada, dados: Dictionary) -> void:
	var t := b.terminal
	b.sessao = t.sessao
	b.contexto = TraducoesMissao.aplicar(t.missao, dados)
	b.contexto["missao"] = t.missao
	b.estudo.receber(b.contexto)
	_reagendar(b)
	if b.estudo.validavel:
		disponivel.emit(t.missao)


func encerrar(b: Bancada) -> void:
	if bancadas.get(b.terminal.identidade) != b:
		return
	bancadas.erase(b.terminal.identidade)
	var id := b.estudo.missao
	if _disponivel(id) == null:
		esquecer(id)
		expirou.emit(id)


func invalidar(id := "") -> void:
	for b: Bancada in bancadas.values():
		if id.is_empty() or b.estudo.missao == id:
			b.sessao = -1
			b.validar_em = -1.0
	esquecer(id)


func esquecer(id: String) -> void:
	if id.is_empty():
		_leituras.clear()
	else:
		_leituras.erase(id)


func _disponivel(id: String) -> Bancada:
	if id.is_empty():
		return null
	for b: Bancada in bancadas.values():
		if b.estudo.missao == id and b.aberta() and b.estudo.validavel:
			return b
	return null


func consultar(ator: String) -> bool:
	var b := _disponivel(PARCEIROS.get(ator, ""))
	if b == null or b.sessao <= 0:
		return false
	b.validar_em = 0.0
	return true


func apoio(ator: String) -> ContextoPedagogico:
	var b := _disponivel(PARCEIROS.get(ator, ""))
	if b == null or b.estudo.enunciados.is_empty():
		return null
	return b.estudo


func dica(ator: String) -> String:
	var contexto := apoio(ator)
	if contexto == null:
		return ""
	consultar(ator)
	var etapa := contexto.primeiro_pendente()
	if etapa < 0:
		var leitura := objetivos(contexto.missao)
		if leitura.is_empty() or leitura.has(null) or leitura.has(false):
			return Roteiro.fala("brain.aguardar")
		return CatalogoIdiomas.localizar("Objetivos verificados")
	var linhas := PackedStringArray([contexto.objetivo_atual()])
	var orientacao := contexto.orientacao_atual()
	if not orientacao.is_empty():
		linhas.append(orientacao)
	if contexto.diagnosticos.has(etapa):
		linhas.append(contexto.diagnosticos[etapa])
	var pista := contexto.proxima_dica()
	if not pista.is_empty():
		linhas.append(pista)
	return "\n".join(linhas)


func _reagendar(b: Bancada) -> void:
	b.sem_leitura = 0.0
	b.validar_em = INTERVALOS.get(b.estudo.missao, -1.0)


func atualizar(delta: float) -> void:
	for b: Bancada in bancadas.values():
		if not b.aberta() or b.sessao == 0:
			continue
		var id := b.estudo.missao
		if INTERVALOS.has(id) and _leituras.has(id):
			b.sem_leitura += delta
			if b.sem_leitura >= 3.0 * INTERVALOS[id]:
				esquecer(id)
				expirou.emit(id)
		if b.validar_em >= 0.0:
			b.validar_em -= delta
			if b.validar_em <= 0.0:
				b.validar_em = INTERVALOS.get(id, -1.0)
				b.terminal.validar()


func receber(b: Bancada, estado: Dictionary) -> bool:
	if not b.aberta() or bancadas.get(b.terminal.identidade) != b:
		return false
	if estado.get("missao") != b.estudo.missao or estado.get("sessao", 0) != b.sessao:
		return false
	if not EstadoObjetivos.validacao_valida(estado, b.estudo.enunciados.size()):
		return false
	# Uma resposta anterior pode chegar enquanto um novo Enter aguarda validação.
	var pendente := b.validar_em
	_reagendar(b)
	if pendente >= 0 and (b.validar_em < 0 or pendente < b.validar_em):
		b.validar_em = pendente
	# A consulta de um parceiro precisa de confirmação mesmo sem transição.
	confirmada.emit(estado.duplicate(true))
	projetar(b.estudo.missao, estado)
	return true


func objetivos(id: String) -> Array:
	return _leituras[id].objetivos.duplicate() if _leituras.has(id) else []


func projetar(id: String, estado: Dictionary) -> void:
	var valores: Array = estado.objetivos.duplicate()
	var observados: Array = estado.get("observados", [])
	for i in mini(observados.size(), valores.size()):
		if not observados[i]:
			valores[i] = null
	var sondas := {}
	if estado.get("sondas") is Dictionary:
		for chave in estado.sondas:
			if estado.sondas[chave] is bool:
				sondas[chave] = estado.sondas[chave]
	var atual := {"objetivos": valores, "sondas": sondas}
	if _leituras.get(id) == atual:
		return
	_leituras[id] = atual
	mudou.emit(id, valores.duplicate(), sondas.duplicate())
