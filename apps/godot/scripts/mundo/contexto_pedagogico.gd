class_name ContextoPedagogico
extends RefCounted
## Um contexto por missão na estação, inclusive quando ela tem duas bancadas ou o PTY termina.

var missao: String
var objetivos := EstadoObjetivos.new()
var enunciados: Array = []
var dicas: Array = []
var dicas_lidas := 0
var dica := ""
var feedback := ""
var validavel := false
var diagnosticos: Dictionary = {}
var etapa_dicas := -1
var sondas := {}
var rolagem := 0


func _init(nome: String) -> void:
	missao = nome
	validavel = missao != "treino"


func receber(contexto: Dictionary) -> void:
	var novos_enunciados: Array = contexto.get("objetivos", [])
	var novas_dicas: Array = contexto.get("dicas", [])
	if enunciados != novos_enunciados:
		objetivos.limpar()
		diagnosticos.clear()
		feedback = ""
	if dicas != novas_dicas:
		dicas_lidas = 0
		dica = ""
	enunciados = novos_enunciados
	dicas = novas_dicas
	validavel = contexto.get("validavel", validavel) == true


func texto(campo: String) -> String:
	var base: Dictionary = CatalogoIdiomas.buscar("pt", "pedagogia", missao, {})
	var localizado: Dictionary = CatalogoIdiomas.buscar(CatalogoIdiomas.idioma_ativo, "pedagogia", missao, {})
	return str(localizado.get(campo, base.get(campo, "")))


func introducao() -> String:
	var fala := texto("intro")
	if not fala.is_empty():
		return fala
	return GuiaRadio.briefing() if missao == ObservadorRadio.MISSAO else Campanha.apresentacao(missao)


func proxima_dica() -> String:
	if missao == PrimeirosPassos.MISSAO:
		_reiniciar_dicas_da_etapa()
	var indice := dicas_lidas
	match Configuracoes.perfil_ativo:
		"Filhote": indice += 1
		"Veterano": indice = 0
		"Explorador":
			if not dicas.is_empty():
				indice %= dicas.size()
	dica = _dica_no_indice(indice)
	dicas_lidas += 1
	return dica


func dica_automatica() -> String:
	if Configuracoes.perfil_ativo != "Filhote" or enunciados.is_empty() or primeiro_pendente() < 0:
		return ""
	return _dica_no_indice(0)


func _dica_no_indice(indice: int) -> String:
	if missao == PrimeirosPassos.MISSAO:
		return PrimeirosPassos.dica(primeiro_pendente(), indice)
	var etapa := primeiro_pendente()
	if indice == 0 and etapa > 0:
		var pista_etapa := texto("pista_%d" % etapa)
		if not pista_etapa.is_empty():
			return pista_etapa
	if dicas.is_empty():
		return ""
	indice = mini(indice, dicas.size() - 1)
	return CatalogoIdiomas.localizar("Dica %d de %d: %s") % [indice + 1, dicas.size(), dicas[indice]]


func _reiniciar_dicas_da_etapa() -> void:
	var etapa := primeiro_pendente()
	if etapa != etapa_dicas:
		etapa_dicas = etapa
		dicas_lidas = 0
		dica = ""


func restantes() -> int:
	var contagem := 0
	for i in enunciados.size():
		if not objetivos.cumprido(i):
			contagem += 1
	return contagem


func primeiro_pendente() -> int:
	for i in enunciados.size():
		if not objetivos.cumprido(i):
			return i
	return -1


func mostra_orientacao() -> bool:
	return Configuracoes.perfil_ativo != "Veterano"


func orientacao_atual() -> String:
	var etapa := primeiro_pendente()
	if etapa < 0 or missao == PrimeirosPassos.MISSAO or not mostra_orientacao():
		return ""
	return texto("passo_%d" % etapa)


func objetivo_atual() -> String:
	var i := primeiro_pendente()
	return "" if i < 0 else str(enunciados[i])


func observar_validacao(estado: Dictionary) -> Array[int]:
	var recebidas: Variant = estado.get("sondas")
	sondas = recebidas.duplicate() if recebidas is Dictionary else {}
	var anterior := primeiro_pendente()
	var novos := objetivos.atualizar(estado["objetivos"], estado.get("observados", []))
	diagnosticos = DiagnosticoPedagogico.explicar(missao, estado, texto)
	var etapa := primeiro_pendente()
	if missao == PrimeirosPassos.MISSAO:
		_reiniciar_dicas_da_etapa()
	elif anterior != etapa:
		dica = ""
		if etapa >= 0:
			dicas_lidas = 0
	return novos


func aprender(estado: Dictionary, progresso: Progresso) -> Dictionary:
	var novos := observar_validacao(estado)
	var cumpridas: Array[int] = []
	for i in enunciados.size():
		if objetivos.cumprido(i):
			cumpridas.append(i)
	if missao == PrimeirosPassos.MISSAO:
		novos = cumpridas.filter(func(i: int) -> bool: return not progresso.etapas_tutorial.has(i))
	return {"novos": novos, "salvo": progresso.registrar_aprendizado(missao, cumpridas)}


func registrar_objetivo(indice: int) -> String:
	var explicacao := texto("feedback_%d" % indice)
	if missao == Campanha.LINUX:
		feedback = "✓ " + explicacao
		return feedback
	feedback = "✓ " + str(enunciados[indice])
	if not explicacao.is_empty():
		feedback += "\n" + explicacao
	return feedback


func limpar() -> void:
	objetivos.limpar()
	sondas.clear()
	dicas_lidas = 0
	dica = ""
	feedback = ""
	rolagem = 0
	diagnosticos.clear()
	etapa_dicas = -1
