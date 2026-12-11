class_name GuiaRadio
extends RefCounted
## Orientações do técnico para consultar na estação e no painel.

static func objetivos(originais: Array) -> Array:
	if Configuracoes.idioma_ativo != "en":
		return originais
	return [
		"Save only the radio log's error lines in ~/erros.log",
		"Count the errors and record the number in ~/total.txt",
		"Record the antenna with the most failures in ~/antena.txt",
		"Restore the frequency in ~/radio/radio.conf and retain the other settings",
	]


static func dicas() -> Array:
	if Configuracoes.idioma_ativo == "en":
		return [
			"Read ~/radio/README-en.txt (LEIA-ME.txt in older labs). Look at the first few log lines with head.",
			"Find how the log labels errors. grep selects lines, and > writes the result to a file.",
			"Use grep -c or wc -l to count. A pipe lets the next command read the first command's output.",
			"Find the calibration entry. Edit only the frequency with nano or sed, then check the radio indicator.",
		]
	return [
		"Leia ~/radio/LEIA-ME.txt. Veja as primeiras linhas do registro com head.",
		"Descubra como o registro identifica erros. grep seleciona linhas, e > grava o resultado em um arquivo.",
		"Use grep -c ou wc -l para contar. O pipe faz o próximo comando ler a saída do primeiro.",
		"Encontre a entrada de calibração. Altere só a frequência com nano ou sed e confira a luz do rádio.",
	]


static func briefing() -> String:
	return Configuracoes.texto(
		"Técnico: perdi o contato com a base. Compare os erros e a calibração no registro. A luz do rádio ajuda a verificar o reparo.",
		"Technician: I lost contact with base. Compare the errors and calibration in the log. The radio light helps verify the repair.")


static func conclusao() -> String:
	return Configuracoes.texto(
		"A frequência da calibração devolveu o sinal. Filtrar registros e preservar as outras opções também ajuda a diagnosticar serviços reais.",
		"The calibration frequency restored the signal. Filtering logs and retaining other settings also helps diagnose real services.")
