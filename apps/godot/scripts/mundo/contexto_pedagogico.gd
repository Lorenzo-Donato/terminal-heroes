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
var primeiros_passos := false
var rolagem := 0


func _init(nome: String) -> void:
	missao = nome
	validavel = missao != "treino"


func receber(contexto: Dictionary) -> void:
	var novos_enunciados: Array = contexto.get("objetivos", [])
	var novas_dicas: Array = contexto.get("dicas", [])
	if enunciados != novos_enunciados:
		objetivos.limpar()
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


func objetivo_atual() -> String:
	for i in enunciados.size():
		if not objetivos.cumprido(i):
			return str(enunciados[i])
	return ""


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
