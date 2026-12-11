class_name Campanha
extends RefCounted
## A campanha da vertical slice: as missões em ordem, cada uma num laboratório próprio, validadas
## pelo labd. O CRT abre a primeira que ainda não foi concluída; a última é a Permission Gate, que
## destrava a porta do servidor. O que cada missão pede e confere está nos manifestos do labd
## (content/missions); aqui ficam só a ordem e o que o pinguim da estação fala sobre cada uma.

const PORTA := "permission-gate"
const MISSOES := ["who-am-i", "forgotten-manual", "home-for-everything", "before-the-storm", "silent-radio", PORTA]

const TITULOS := {
	"who-am-i": "Who Am I?",
	"forgotten-manual": "The Forgotten Manual",
	"home-for-everything": "A Home for Everything",
	"before-the-storm": "Before the Storm",
	"silent-radio": "The Silent Radio",
	PORTA: "The Permission Gate",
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
const APRESENTACAO_EN := {
	"who-am-i": "Welcome to Antarctica Station, recruit! The base radio needs to know who is calling. Use the beige CRT and read the message left for you. Press F1 for a hint if you get stuck.",
	"forgotten-manual": "The librarian left a code in a hidden file. You do not need to memorize every command; knowing how to read the manual is the real skill.",
	"home-for-everything": "The supply room is a mess of photos, notes, and temporary files. Give each kind its own place.",
	"before-the-storm": "A storm is coming and the station's disk may fail. Copy the maps and newest journal to the backup disk. Keep the originals.",
	"silent-radio": "The storm knocked out the base radio. Its log has too many lines to inspect by eye; let the commands find the pattern.",
	PORTA: "The server door is stuck after someone changed its file permissions. The controller needs to read its configuration, while outsiders must not.",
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
const PARABENS_EN := {
	"who-am-i": "The radio recognizes you, penguin! The library needs help next. Return to the CRT.",
	"forgotten-manual": "You found the code by reading the manual. Finding information beats memorizing it. Next, the supply room.",
	"home-for-everything": "Everything has a place now. Look at the sky: we need a backup before the storm.",
	"before-the-storm": "Backup complete, with the originals still in place. You found your way around the directories just in time.",
	"silent-radio": "The radio is tuned again. Filtering logs and connecting commands also helps diagnose real services. Next, the server door.",
	PORTA: "The controller can read the configuration, outsiders cannot, and the door is open. These are precise permissions.",
}


static func apresentacao(missao: String) -> String:
	return str((APRESENTACAO_EN if Configuracoes.idioma_ativo == "en" else APRESENTACAO).get(missao, ""))


static func parabens(missao: String) -> String:
	return str((PARABENS_EN if Configuracoes.idioma_ativo == "en" else PARABENS).get(missao, ""))


## A primeira missão ainda não concluída; com tudo concluído, a última (para jogar de novo).
static func proxima(progresso: Progresso) -> String:
	for missao in MISSOES:
		if not progresso.completa(missao):
			return missao
	return MISSOES.back()


## Quantas missões da campanha já foram concluídas.
static func concluidas(progresso: Progresso) -> int:
	return MISSOES.filter(func(m: String) -> bool: return progresso.completa(m)).size()
