class_name EventosMissao
extends RefCounted
## A Godot traduz observações do labd em eventos da estação. As regras e as ações são locais.

enum Gatilho { OBJETIVO_CONCLUIDO, MISSAO_CONCLUIDA, RADIO_RESTAURADO, RADIO_INDISPONIVEL, RADIO_DEGRADADO, RADIO_RECUPERANDO }
enum TipoAcao { ABRIR_SERVIDOR, DEFINIR_CLIMA, AVISO, FALA, AVISO_RADIO, FALA_RADIO }


class Evento:
	var missao: String
	var gatilho: Gatilho
	var objetivo: int

	func _init(nome: String, momento: Gatilho, indice := -1) -> void:
		missao = nome
		gatilho = momento
		objetivo = indice

	func valido() -> bool:
		if missao.is_empty():
			return false
		match gatilho:
			Gatilho.OBJETIVO_CONCLUIDO:
				return objetivo >= 0
			Gatilho.MISSAO_CONCLUIDA, Gatilho.RADIO_RESTAURADO, Gatilho.RADIO_INDISPONIVEL, Gatilho.RADIO_DEGRADADO, Gatilho.RADIO_RECUPERANDO:
				return objetivo == -1
		return false


class Acao:
	var tipo: TipoAcao
	var valor: String
	var ingles: String

	func _init(acao: TipoAcao, argumento := "", traducao := "") -> void:
		tipo = acao
		valor = argumento
		ingles = traducao

	func mensagem() -> String:
		return Configuracoes.texto(valor, ingles) if not ingles.is_empty() else valor

	func valida() -> bool:
		match tipo:
			TipoAcao.ABRIR_SERVIDOR:
				return valor.is_empty()
			TipoAcao.DEFINIR_CLIMA:
				return valor in [Clima.LIMPO, Clima.TEMPESTADE]
			TipoAcao.AVISO, TipoAcao.FALA, TipoAcao.AVISO_RADIO, TipoAcao.FALA_RADIO:
				return not valor.strip_edges().is_empty()
		return false

	func de_estado() -> bool:
		return tipo in [TipoAcao.ABRIR_SERVIDOR, TipoAcao.DEFINIR_CLIMA]


class Regra:
	var evento: Evento
	var acoes: Array[Acao]

	func _init(condicao: Evento, efeitos: Array[Acao]) -> void:
		evento = condicao
		acoes = efeitos

	func corresponde(outro: Evento) -> bool:
		return outro.missao == evento.missao and outro.gatilho == evento.gatilho and outro.objetivo == evento.objetivo


class Estado:
	var servidor_aberto := false
	var clima := Clima.LIMPO

	func aplicar(acao: Acao) -> void:
		match acao.tipo:
			TipoAcao.ABRIR_SERVIDOR:
				servidor_aberto = true
			TipoAcao.DEFINIR_CLIMA:
				clima = acao.valor


static var _regras: Array[Regra] = [
	Regra.new(Evento.new("before-the-storm", Gatilho.MISSAO_CONCLUIDA), [
		Acao.new(TipoAcao.DEFINIR_CLIMA, Clima.TEMPESTADE),
		Acao.new(TipoAcao.AVISO, "Lá fora, a nevasca começou.\nO rádio da base chiou e ficou mudo.", "The blizzard has started.\nThe station radio crackled and went silent."),
		Acao.new(TipoAcao.FALA, "Viu a nevasca? Bem na hora do backup! Mas o rádio caiu com a tempestade. Volta ao CRT, precisamos dele de novo.", "The blizzard knocked out the radio just after the backup. Return to the CRT to investigate."),
	]),
	Regra.new(Evento.new("silent-radio", Gatilho.OBJETIVO_CONCLUIDO, 0), [
		Acao.new(TipoAcao.AVISO, "O registro mostra os erros: a antena perde o sinal o tempo todo.", "The error log shows repeated signal loss at the antenna."),
	]),
	Regra.new(Evento.new("silent-radio", Gatilho.MISSAO_CONCLUIDA), [
		Acao.new(TipoAcao.DEFINIR_CLIMA, Clima.LIMPO),
		Acao.new(TipoAcao.AVISO, "A tempestade passou.", "The storm has passed."),
		Acao.new(TipoAcao.FALA, "Relatório conferido. Agora só falta a porta do servidor, que travou com essa confusão toda.", "Report confirmed. The server door is still locked after the storm."),
	]),
	Regra.new(Evento.new("silent-radio", Gatilho.RADIO_RESTAURADO), [
		Acao.new(TipoAcao.FALA_RADIO, "Técnico: ouvi a base! O rádio voltou em 147.30 MHz.", "Technician: I hear the station! Radio is back on 147.30 MHz."),
	]),
	Regra.new(Evento.new("silent-radio", Gatilho.RADIO_INDISPONIVEL), [
		Acao.new(TipoAcao.AVISO_RADIO, "Rádio sem sinal. Confira a frequência.", "Radio off air. Check the frequency."),
	]),
	Regra.new(Evento.new("silent-radio", Gatilho.RADIO_DEGRADADO), [
		Acao.new(TipoAcao.AVISO_RADIO, "Sinal fraco. Confira o restante de radio.conf.", "Weak signal. Check the remaining settings in radio.conf."),
	]),
	Regra.new(Evento.new("silent-radio", Gatilho.RADIO_RECUPERANDO), [
		Acao.new(TipoAcao.AVISO_RADIO, "Sinal localizado. Confirmando estabilidade…", "Signal found. Checking stability…"),
	]),
	Regra.new(Evento.new(Campanha.PORTA, Gatilho.MISSAO_CONCLUIDA), [
		Acao.new(TipoAcao.ABRIR_SERVIDOR),
		Acao.new(TipoAcao.AVISO, "Porta aberta!"),
	]),
]


static func acoes(evento: Evento) -> Array[Acao]:
	var lista: Array[Acao] = []
	if not evento.valido():
		return lista
	for regra in _regras:
		if regra.corresponde(evento):
			for acao in regra.acoes:
				if acao.valida():
					lista.append(acao)
	return lista


## Reconstrói o estado das missões salvas na ordem da campanha. Avisos e falas não são repetidos.
static func estado(progresso: Progresso) -> Estado:
	var mundo := Estado.new()
	for missao in Campanha.MISSOES:
		if progresso.completa(missao):
			for acao in acoes(Evento.new(missao, Gatilho.MISSAO_CONCLUIDA)):
				mundo.aplicar(acao)
	return mundo
