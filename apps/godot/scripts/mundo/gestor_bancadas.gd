class_name GestorBancadas
extends RefCounted
## Gerencia o ciclo de vida das bancadas (criação, troca, limite de 4 PTYs, validação e reset),
## isolando a orquestração de terminais da composição da estação.

const CENA_TERMINAL := preload("res://cenas/terminal.tscn")
const Bancada := PenguinBrain.Bancada
const LIMITE_PTYS := 4
const PROLOGO := PrimeirosPassos.MISSAO

signal aviso(texto: String, destacar: bool)
signal terminal_criado(terminal: TerminalVivo)
signal terminal_descartado(terminal: TerminalVivo)
signal missao_aberta(bancada: Bancada)
signal validacao_recebida(estado: Dictionary, bancada: Bancada)
signal painel_desatualizado(bancada: Bancada)
signal missao_concluida(missao: String)
signal sessao_saindo(era_ativa: bool)
signal sessao_encerrada(bancada: Bancada)
signal reinicio_iniciado(missao: String)
signal reinicio_finalizado(missao: String, confirmado: bool)

var brain: PenguinBrain
var cliente: ClienteLabd
var progresso: Progresso
var moldura: Control
var conectar_terminal := true

var ativa: Bancada
var reiniciando := ""

var terminal: TerminalVivo:
	get:
		return ativa.terminal if ativa != null else null


func instalar(cerebro: PenguinBrain, lab: ClienteLabd, salvo: Progresso, conteiner: Control, conectar: bool) -> void:
	brain = cerebro
	cliente = lab
	progresso = salvo
	moldura = conteiner
	conectar_terminal = conectar


func missao_atual() -> String:
	if progresso.tutorial_ativo and not progresso.completa(PrimeirosPassos.MISSAO):
		return PrimeirosPassos.MISSAO
	return Campanha.proxima(progresso)


func proxima_atividade() -> String:
	if terminal == null or terminal.identidade != "crt":
		return ""
	if terminal.missao == PrimeirosPassos.MISSAO:
		return Campanha.proxima(progresso)
	return Campanha.seguinte(progresso, terminal.missao)


func preparar_troca(missao: String) -> String:
	if missao.is_empty() or terminal == null:
		return "ignorar"
	if terminal.abertura_pendente():
		ativa.troca_pendente = missao
		return "aguardar"
	var tutorial := missao == PrimeirosPassos.MISSAO
	if (tutorial or terminal.missao == PrimeirosPassos.MISSAO) and not progresso.ativar_tutorial(tutorial):
		aviso.emit(PrimeirosPassos.erro_save(), false)
		return "erro"
	return "pronto"


func consumir_troca(bancada: Bancada) -> String:
	if bancada != ativa or terminal == null or terminal.abertura_pendente():
		return ""
	var missao := bancada.troca_pendente
	bancada.troca_pendente = ""
	return missao


func abrir(missao: String, identidade: String, rolagem_atual: int) -> Dictionary:
	if missao == reiniciando:
		return {"ok": false}
	if not brain.bancadas.has(identidade) and brain.bancadas.size() >= LIMITE_PTYS:
		aviso.emit(Roteiro.fala("rota.limite"), true)
		return {"ok": false}
	if progresso.reinicios_pendentes.has(missao):
		enviar_reinicio(missao)
		aviso.emit(CatalogoIdiomas.localizar("Concluindo o reset pendente. Tente abrir a bancada novamente."), false)
		return {"ok": false}
	if ativa != null:
		ativa.estudo.rolagem = rolagem_atual
	var bancada: Bancada = brain.bancadas.get(identidade)
	if bancada != null and bancada.terminal.missao != missao:
		descartar(bancada)
		bancada = null
	if bancada == null:
		bancada = _criar(missao, identidade)
	var trocou := ativa != bancada
	if trocou:
		if terminal != null and terminal.visible:
			terminal.ocultar()
		ativa = bancada
	return {"ok": true, "trocou": trocou, "rolagem": bancada.estudo.rolagem}


func _criar(missao: String, identidade: String) -> Bancada:
	var t: TerminalVivo = CENA_TERMINAL.instantiate()
	t.missao = missao
	t.identidade = identidade
	var bancada := brain.registrar(t)
	t.cliente = cliente
	t.conectar_ao_abrir = conectar_terminal
	t.missao_aberta.connect(_ao_abrir_missao.bind(bancada))
	t.sessao_encerrada.connect(_ao_encerrar_sessao.bind(bancada))
	t.validacao.connect(_ao_validar.bind(bancada))
	t.hide()
	moldura.add_child(t)
	terminal_criado.emit(t)
	return bancada


func _ao_abrir_missao(contexto: Dictionary, bancada: Bancada) -> void:
	brain.abrir(bancada, contexto)
	missao_aberta.emit(bancada)
	if contexto.get("validavel", false):
		bancada.terminal.validar()


func _ao_validar(estado: Dictionary, bancada: Bancada) -> void:
	if bancada.estudo.missao == reiniciando or not brain.receber(bancada, estado):
		return
	validacao_recebida.emit(estado, bancada)
	_verificar_checkpoint(estado, bancada)
	painel_desatualizado.emit(bancada)


func _verificar_checkpoint(estado: Dictionary, bancada: Bancada) -> void:
	var missao := bancada.terminal.missao
	var rastreada := missao in [Campanha.REVISAO, PrimeirosPassos.MISSAO, Campanha.SINAIS, Campanha.LINUX, Campanha.VIGIA, Campanha.RONDA, Campanha.PULSO] or missao in Campanha.MISSOES
	if not rastreada or progresso.completa(missao):
		return
	if estado["completa"]:
		bancada.estudo.dica = ""
		missao_concluida.emit(missao)
	elif estado.get("checkpoint_pendente") == true:
		bancada.validar_em = 1.0
		aviso.emit(CatalogoIdiomas.localizar("Guardando os arquivos da missão…"), true)
	elif estado.has("erro_checkpoint"):
		aviso.emit(CatalogoIdiomas.localizar("Objetivos cumpridos. Falhou ao guardar os arquivos do laboratório. Confira o espaço e valide novamente."), true)


func _ao_encerrar_sessao(_codigo: int, bancada: Bancada) -> void:
	sessao_saindo.emit(bancada == ativa)
	descartar(bancada)
	sessao_encerrada.emit(bancada)


func descartar(bancada: Bancada) -> void:
	var t := bancada.terminal
	if t == null:
		return
	terminal_descartado.emit(t)
	brain.encerrar(bancada)
	t.liberar_sessao()
	t.hide()
	t.queue_free()
	bancada.terminal = null


func reiniciar() -> void:
	if not reiniciando.is_empty():
		return
	var missao := terminal.missao if terminal != null else missao_atual()
	if terminal == null and ativa != null and ativa.estudo.missao in [Campanha.REVISAO, Campanha.SINAIS, Campanha.LINUX, Campanha.VIGIA]:
		missao = ativa.estudo.missao
	if not conectar_terminal:
		reinicio_iniciado.emit(missao)
		_repor_progresso(missao)
		return
	if not progresso.solicitar_reinicio(missao):
		aviso.emit(CatalogoIdiomas.localizar("Não foi possível registrar o reset no save."), true)
		return
	enviar_reinicio(missao)


func enviar_reinicio(missao: String) -> void:
	if not reiniciando.is_empty() or not conectar_terminal:
		return
	if not cliente.conectado() and not cliente.iniciar():
		return
	reiniciando = missao
	brain.invalidar(missao)
	reinicio_iniciado.emit(missao)
	if terminal != null and terminal.missao == missao and terminal.sessao > 0:
		terminal.reiniciar_missao()
	else:
		cliente.enviar(ProtocoloLabd.reiniciar(missao))


func reconciliar_reinicios() -> void:
	if not progresso.reinicios_pendentes.is_empty():
		enviar_reinicio(progresso.reinicios_pendentes[0])


func ao_receber_labd(mensagem: Dictionary) -> void:
	match mensagem.get("tipo", ""):
		"ola":
			reconciliar_reinicios()
		"falha_autosave":
			aviso.emit(CatalogoIdiomas.localizar("Falhou ao guardar o trabalho. O jogo vai tentar novamente."), false)
		"missao_reiniciada":
			if not reiniciando.is_empty() and mensagem.get("missao", "") == reiniciando:
				var missao := reiniciando
				var confirmado := _repor_progresso(missao)
				reiniciando = ""
				if confirmado:
					reconciliar_reinicios()
		"erro":
			if not reiniciando.is_empty() and not mensagem.has("terminal") and not mensagem.has("sessao"):
				var missao := reiniciando
				reiniciando = ""
				reinicio_finalizado.emit(missao, false)
				aviso.emit(str(mensagem.get("motivo", "")), false)


func ao_desconectar() -> void:
	var missao := reiniciando
	reiniciando = ""
	if not missao.is_empty():
		reinicio_finalizado.emit(missao, false)


func _repor_progresso(missao: String) -> bool:
	var confirmado := progresso.confirmar_reinicio(missao)
	if not confirmado:
		aviso.emit(CatalogoIdiomas.localizar("Não foi possível gravar o progresso após o reset."), true)
	else:
		brain.estudo(missao).limpar()
	reinicio_finalizado.emit(missao, confirmado)
	return confirmado
