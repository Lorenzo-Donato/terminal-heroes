class_name DiagnosticoPedagogico
extends RefCounted
## Sondas explicam falhas já observadas. Somente os verificadores do manifesto aprovam entregas.

const ENTREGAS_IDENTIDADE := ["resposta", "identidade", "uid"]
const MANUAL := Campanha.MANUAL
const ORGANIZACAO := "home-for-everything"
const ENTREGAS_MANUAL := ["codigo", "linhas", "ordenados"]


static func explicar(missao: String, estado: Dictionary, texto: Callable) -> Dictionary:
	var sondas: Variant = estado.get("sondas", {})
	if not sondas is Dictionary or (sondas.is_empty() and missao != Campanha.PORTA):
		return {}
	var observados: Array = estado.get("observados", [])
	var cumpridos: Array = estado["objetivos"]
	var diagnosticos := {}
	for i in cumpridos.size():
		if cumpridos[i] or (not observados.is_empty() and not observados[i]):
			continue
		if missao == Campanha.PORTA and i == 0 and (cumpridos.size() < 4 or not cumpridos[3]):
			continue # A leitura também compara o conteúdo. Primeiro restaure o texto.
		var mensagem := _mensagem(missao, i, sondas, cumpridos, texto)
		if not mensagem.is_empty():
			diagnosticos[i] = mensagem
	return diagnosticos


static func _mensagem(missao: String, i: int, sondas: Dictionary, cumpridos: Array, texto: Callable) -> String:
	match missao:
		Campanha.PORTA:
			return _por_indice(i, ["leitura", "visitante", "escrita", "conteudo"], texto)
		Campanha.RADIO:
			if i == 3 and sondas.get("portadora") is bool:
				return texto.call("diagnostico_parcial" if sondas.portadora else "diagnostico_frequencia")
			return _por_indice(i, ["erros", "total", "antena"], texto)
		Campanha.VIGIA:
			return _vigia(i, sondas, texto)
		Campanha.RONDA:
			return _ronda(i, sondas, texto)
		Campanha.PULSO:
			return _pulso(i, sondas, texto)
		PrimeirosPassos.MISSAO:
			return PrimeirosPassos.diagnostico(i, sondas) if i < PrimeirosPassos.ARQUIVOS.size() else ""
		DiagnosticoTempestade.MISSAO:
			var mensagens := PackedStringArray()
			for chave in DiagnosticoTempestade.causas(i, sondas, cumpridos):
				if not chave.is_empty():
					mensagens.append(texto.call(chave))
			return " ".join(mensagens)
		Campanha.IDENTIDADE:
			return _identidade(i, sondas, texto)
		MANUAL:
			return _manual(i, sondas, texto)
		ORGANIZACAO:
			var chave := _organizacao(i, sondas)
			return texto.call(chave) if not chave.is_empty() else ""
	return ""


static func _vigia(i: int, sondas: Dictionary, texto: Callable) -> String:
	if i == 0 and sondas.get("shell-presente") is bool:
		return texto.call("shell_divergente" if sondas["shell-presente"] else "shell_ausente")
	if i == 1 and sondas.get("aceso") is bool:
		if not sondas.aceso:
			return texto.call("sem_processo" if sondas.get("registro") == true else "apagado")
		return texto.call("divergente" if sondas.get("registro") == true else "ativo")
	return ""


static func _ronda(i: int, sondas: Dictionary, texto: Callable) -> String:
	if i == 0 and sondas.get("alertas-presente") is bool:
		return texto.call("alertas_divergente" if sondas["alertas-presente"] else "alertas_ausente")
	if i == 1 and sondas.get("setores-presente") is bool:
		return texto.call("setores_divergente" if sondas["setores-presente"] else "setores_ausente")
	if i == 2 and sondas.get("script-presente") is bool:
		if not sondas["script-presente"]:
			return texto.call("script_ausente")
		if sondas.get("script-executavel") == false:
			return texto.call("script_sem_execucao")
		return texto.call("script_divergente")
	return ""


static func _pulso(i: int, sondas: Dictionary, texto: Callable) -> String:
	if i == 0:
		if sondas.get("cabecalho-preservado") == false:
			return texto.call("cabecalho_perdido")
		if sondas.get("saida-anexada") == false:
			return texto.call("saida_ausente")
		if sondas.get("erros-capturados") == false:
			return texto.call("erros_ausentes")
	if i == 1 and sondas.get("config-estavel") == false:
		return texto.call("config_instavel")
	if i == 2 and sondas.get("servico-rodando") is bool:
		return texto.call("precisa_sighup" if sondas["servico-rodando"] else "servico_parado")
	return ""


static func _por_indice(i: int, chaves: Array, texto: Callable) -> String:
	return texto.call("diagnostico_" + chaves[i]) if i < chaves.size() else ""


static func _identidade(i: int, sondas: Dictionary, texto: Callable) -> String:
	if i >= ENTREGAS_IDENTIDADE.size():
		return ""
	var id: String = ENTREGAS_IDENTIDADE[i]
	match sondas.get(id + "-presente"):
		false:
			return str(texto.call("diagnostico_ausente")) % (id + ".txt")
		true:
			return texto.call("diagnostico_" + id)
	return ""


static func _manual(i: int, sondas: Dictionary, texto: Callable) -> String:
	if i >= ENTREGAS_MANUAL.size():
		return ""
	var id: String = ENTREGAS_MANUAL[i]
	var existe: Variant = sondas.get(id + "-presente")
	if existe == false:
		return str(texto.call("diagnostico_ausente")) % (id + ".txt")
	if existe != true:
		return ""
	var legivel: Variant = sondas.get(id + "-legivel")
	if legivel == false:
		return str(texto.call("diagnostico_ilegivel")) % (id + ".txt")
	if legivel != true:
		return ""
	if id == "linhas" and sondas.get("linhas-com-numero") == false:
		return texto.call("diagnostico_linhas_sem_numero")
	if id == "ordenados" and sondas.get("ordenados-iguais") == true:
		return texto.call("diagnostico_ordem_original")
	return texto.call("diagnostico_" + id + "_divergente")


static func _organizacao(i: int, sondas: Dictionary) -> String:
	match i:
		0:
			if sondas.get("pasta-fotos") == false or sondas.get("pasta-notas") == false:
				return "diagnostico_pastas"
		1: return _movimento("fotos", sondas)
		2: return _movimento("notas", sondas)
		3:
			if sondas.get("temporarios-restantes") == true:
				return "diagnostico_temporarios"
	return ""


static func _movimento(tipo: String, sondas: Dictionary) -> String:
	if sondas.get("pasta-" + tipo) == false:
		return "diagnostico_destino_" + tipo
	if sondas.get("gravavel-" + tipo) == false and sondas.get("pasta-" + tipo) == true:
		return "diagnostico_permissao_" + tipo
	if sondas.get("bagunca-presente") == false:
		return "diagnostico_origem_ausente"
	if sondas.get(tipo + "-origem") == true:
		return "diagnostico_origem_" + tipo
	if sondas.get(tipo + "-origem") == false and sondas.get("pasta-" + tipo) == true:
		return "diagnostico_arquivos_" + tipo
	return ""
