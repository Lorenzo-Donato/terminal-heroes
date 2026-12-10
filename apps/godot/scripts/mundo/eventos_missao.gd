class_name EventosMissao
extends RefCounted
## O que o mundo faz quando o jogador avança no Linux: os eventos de cada missão, declarados como
## dados, e o estado do mundo que resulta deles. É a primeira peça do "cérebro" dos terminais: o
## labd observa o Linux e diz o que foi cumprido; aqui se decide o que isso muda na estação.
##
## Um evento tem `quando` ("objetivo_concluido", com o índice do `objetivo`, ou "missao_concluida")
## e uma lista de `acoes`. Há dois tipos de ação:
##   - de estado, que ficam valendo e são refeitas ao carregar o jogo ou reiniciar uma missão:
##       {"tipo": "abrir", "alvo": "servidor"}       portão e painel da sala do servidor
##       {"tipo": "clima", "valor": "tempestade"}    "tempestade" ou "limpo"
##   - de momento, que só acontecem na hora:
##       {"tipo": "aviso", "texto": "..."}           aviso na tela
##       {"tipo": "fala", "texto": "..."}            o que o pinguim da estação diz na próxima conversa

const ESTADO_INICIAL := {"servidor_aberto": false, "clima": "limpo"}
const TIPOS_DE_ESTADO := ["abrir", "clima"]

const EVENTOS := {
	"before-the-storm": [
		{"quando": "missao_concluida", "acoes": [
			{"tipo": "clima", "valor": "tempestade"},
			{"tipo": "aviso", "texto": "Lá fora, a nevasca começou.\nO rádio da base chiou e ficou mudo."},
			{"tipo": "fala", "texto": "Viu a nevasca? Bem na hora do backup! Mas o rádio caiu com a tempestade. Volta ao CRT, precisamos dele de novo."},
		]},
	],
	"silent-radio": [
		{"quando": "objetivo_concluido", "objetivo": 0, "acoes": [
			{"tipo": "aviso", "texto": "O registro mostra os erros: a antena perde o sinal o tempo todo."},
		]},
		{"quando": "missao_concluida", "acoes": [
			{"tipo": "clima", "valor": "limpo"},
			{"tipo": "aviso", "texto": "A tempestade passou."},
			{"tipo": "fala", "texto": "Relatório conferido. Agora só falta a porta do servidor, que travou com essa confusão toda."},
		]},
		{"quando": "radio_restaurado", "acoes": [
			{"tipo": "fala_radio", "texto": "Técnico: ouvi a base! O rádio voltou em 147.30 MHz."},
		]},
		{"quando": "radio_indisponivel", "acoes": [
			{"tipo": "aviso_radio", "texto": "Rádio sem sinal. Confira a frequência."},
		]},
	],
	"permission-gate": [
		{"quando": "missao_concluida", "acoes": [
			{"tipo": "abrir", "alvo": "servidor"},
			{"tipo": "aviso", "texto": "Porta aberta!"},
		]},
	],
}


## As ações de um momento da missão. `objetivo` só conta em "objetivo_concluido".
static func acoes(missao: String, quando: String, objetivo := -1) -> Array:
	var lista := []
	for evento in EVENTOS.get(missao, []):
		if evento["quando"] != quando:
			continue
		if quando == "objetivo_concluido" and int(evento.get("objetivo", -1)) != objetivo:
			continue
		lista.append_array(evento["acoes"])
	return lista


## O estado do mundo para um progresso: as ações de estado das missões concluídas, na ordem da
## campanha. Reiniciar uma missão é só recalcular.
static func estado(progresso: Progresso) -> Dictionary:
	var mundo := ESTADO_INICIAL.duplicate()
	for missao in Campanha.MISSOES:
		if progresso.completa(missao):
			for acao in acoes(missao, "missao_concluida"):
				aplicar(mundo, acao)
	return mundo


## Aplica uma ação de estado ao estado do mundo (as de momento não mudam nada).
static func aplicar(mundo: Dictionary, acao: Dictionary) -> void:
	match acao.get("tipo", ""):
		"abrir":
			if acao.get("alvo", "") == "servidor":
				mundo["servidor_aberto"] = true
		"clima":
			mundo["clima"] = str(acao.get("valor", "limpo"))


static func de_momento(acoes_do_evento: Array) -> Array:
	return acoes_do_evento.filter(func(a: Dictionary) -> bool: return not a.get("tipo", "") in TIPOS_DE_ESTADO)
