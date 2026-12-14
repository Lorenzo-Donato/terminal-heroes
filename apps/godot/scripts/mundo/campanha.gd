class_name Campanha
extends RefCounted
## A campanha da vertical slice: as missões em ordem, cada uma num laboratório próprio, validadas
## pelo labd. O CRT abre a primeira que ainda não foi concluída; a última é a Permission Gate, que
## destrava a porta do servidor. O que cada missão pede e confere está nos manifestos do labd
## (content/missions); aqui ficam só a ordem e o que o pinguim da estação fala sobre cada uma.

const IDENTIDADE := "who-am-i"
const MANUAL := "forgotten-manual"
const VIGIA := "night-watch"
const RONDA := "log-watch"
const PULSO := "service-pulse"
const LINUX := "linux-station"
const RADIO := "silent-radio"
const SINAIS := "signal-route"
const PORTA := "permission-gate"
const REVISAO := "two-penguin-review"
const TITULO_REVISAO := "Revisão em Dupla"
const MISSOES := [IDENTIDADE, MANUAL, "home-for-everything", "before-the-storm", RADIO, PORTA]

const TITULOS := {
	LINUX: "Estação Linux",
	VIGIA: "A Vigília da Mina",
	RONDA: "A Ronda dos Logs",
	PULSO: "O Pulso do Gerador",
	SINAIS: "Rota dos Sinais",
	PrimeirosPassos.MISSAO: "The First Boot",
	"who-am-i": "Who Am I?",
	"forgotten-manual": "The Forgotten Manual",
	"home-for-everything": "A Home for Everything",
	"before-the-storm": "Before the Storm",
	"silent-radio": "The Silent Radio",
	PORTA: "The Permission Gate",
	REVISAO: TITULO_REVISAO,
}

## O que o pinguim da estação diz antes de você abrir o terminal da missão.
const APRESENTACAO := {
	"who-am-i": "Bem-vindo à estação Antarctica, recruta! O rádio da base só fala com quem se identifica. Usa aquele CRT bege e lê a mensagem que deixaram pra você. Se travar, aperta F1 no terminal que eu te sopro uma dica.",
	"forgotten-manual": "O bibliotecário sumiu e deixou um código escondido no arquivo. Ninguém decora todos os comandos: o segredo é saber ler o manual.",
	"home-for-everything": "O depósito virou uma bagunça: fotos, notas e lixo, tudo misturado. Arruma pra mim? Uma pasta pra cada coisa.",
	"before-the-storm": "Vem tempestade aí e o disco da estação pode não aguentar. Copia os mapas e o diário pro disco de backup antes que seja tarde. Copiar, hein, não mover!",
	"silent-radio": "A tempestade derrubou o rádio da base. O registro dele tem linha demais pra ler no olho: deixa os comandos procurarem por você.",
	PORTA: "A porta do servidor travou depois que alguém mexeu nas permissões da configuração dela. O controlador da porta precisa ler o arquivo, mas ninguém de fora pode.",
}

## O que ele diz quando a missão acaba.
const PARABENS := {
	"who-am-i": "O rádio reconheceu você, penguin! Agora a biblioteca precisa de ajuda: volta ao CRT.",
	"forgotten-manual": "Achou o código e ainda leu o manual! Quem sabe procurar não precisa decorar. Próxima: o depósito.",
	"home-for-everything": "Que diferença! Cada coisa no seu lugar. Mas olha o céu: vem tempestade. Precisamos de um backup.",
	"before-the-storm": "Backup feito, e com os originais no lugar! Agora você anda pelas pastas sem se perder. Bem a tempo: olha lá fora.",
	"silent-radio": "Frequência conferida! Achar a agulha no palheiro com grep e encadear comandos com | é metade do trabalho num servidor. Agora o desafio de verdade: a porta do servidor.",
	PORTA: "Você conseguiu! O controlador lê a configuração, ninguém de fora lê, e a porta abriu. Isso é permissão certa, não permissão demais.",
}


static func apresentacao(missao: String) -> String:
	return CatalogoIdiomas.localizar(str(APRESENTACAO.get(missao, "")), "apresentacao", missao)


static func parabens(missao: String) -> String:
	return CatalogoIdiomas.localizar(str(PARABENS.get(missao, "")), "parabens", missao)


static func resultado(missao: String) -> String:
	if missao in [PrimeirosPassos.MISSAO, SINAIS, LINUX, VIGIA, RONDA, PULSO]:
		return ContextoPedagogico.new(missao).texto("conclusao")
	if missao == ObservadorRadio.MISSAO:
		return GuiaRadio.conclusao()
	if missao == REVISAO:
		return CatalogoIdiomas.localizar("Relatório entregue a Aurora.")
	return parabens(missao)


static func seguinte(progresso: Progresso, atual: String) -> String:
	var proxima_missao := proxima(progresso)
	return proxima_missao if progresso.completa(atual) and not progresso.completa(proxima_missao) else ""


## A primeira missão ainda não concluída; com tudo concluído, a última (para jogar de novo).
static func proxima(progresso: Progresso) -> String:
	for missao in MISSOES:
		if not progresso.completa(missao):
			return missao
	return MISSOES.back()


## Quantas missões da campanha já foram concluídas.
static func concluidas(progresso: Progresso) -> int:
	return MISSOES.filter(func(m: String) -> bool: return progresso.completa(m)).size()
