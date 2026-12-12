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
	var localizado: Dictionary = CatalogoIdiomas.buscar(Configuracoes.idioma_ativo, "pedagogia", missao, {})
	return str(localizado.get(campo, base.get(campo, "")))


func introducao() -> String:
	var fala := texto("intro")
	if not fala.is_empty():
		return fala
	return GuiaRadio.briefing() if missao == ObservadorRadio.MISSAO else Campanha.apresentacao(missao)


func proxima_dica() -> String:
	if missao == PrimeirosPassos.MISSAO:
		var etapa := primeiro_pendente()
		if etapa != etapa_dicas:
			etapa_dicas = etapa
			dicas_lidas = 0
		var nivel := dicas_lidas
		match Configuracoes.perfil_ativo:
			"Filhote": nivel += 1
			"Veterano": nivel = 1
		dica = PrimeirosPassos.dica(etapa, nivel)
		dicas_lidas += 1
		return dica
	if dicas.is_empty():
		return ""
	var indice := dicas_lidas % dicas.size()
	dicas_lidas += 1
	dica = Configuracoes.localizar("Dica %d de %d: %s") % [indice + 1, dicas.size(), dicas[indice]]
	return dica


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


func objetivo_atual() -> String:
	var i := primeiro_pendente()
	return "" if i < 0 else str(enunciados[i])


func observar_validacao(estado: Dictionary) -> Array[int]:
	var novos := objetivos.atualizar(estado["objetivos"], estado.get("observados", []))
	if missao == DiagnosticoTempestade.MISSAO:
		diagnosticos.clear()
		var causas := DiagnosticoTempestade.explicar(estado)
		for i in causas:
			var mensagens := PackedStringArray()
			for chave in causas[i]:
				if not chave.is_empty():
					mensagens.append(texto(chave))
			if not mensagens.is_empty():
				diagnosticos[i] = " ".join(mensagens)
	return novos


func diagnosticar_tutorial(estado: Dictionary) -> Array[int]:
	var etapa := primeiro_pendente()
	if etapa_dicas != etapa:
		dica = ""
	var observados: Array = estado.get("observados", [])
	var sondas: Dictionary = estado.get("sondas", {})
	var cumpridas: Array[int] = []
	for i in enunciados.size():
		if objetivos.cumprido(i):
			cumpridas.append(i)
			diagnosticos.erase(i)
		elif observados.is_empty() or observados[i]:
			diagnosticos[i] = PrimeirosPassos.diagnostico(i, sondas)
		else:
			diagnosticos.erase(i)
	return cumpridas


func registrar_objetivo(indice: int) -> String:
	var explicacao := texto("feedback_%d" % indice)
	feedback = "✓ " + str(enunciados[indice])
	if not explicacao.is_empty():
		feedback += "\n" + explicacao
	return feedback


func limpar() -> void:
	objetivos.limpar()
	dicas_lidas = 0
	dica = ""
	feedback = ""
	rolagem = 0
	diagnosticos.clear()
	etapa_dicas = -1
