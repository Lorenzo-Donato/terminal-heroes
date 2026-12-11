class_name GuiaRadio
extends RefCounted
## Orientações do técnico para consultar na estação e no painel.

static func briefing() -> String:
	return Configuracoes.texto(
		"Técnico: perdi o contato com a base. Compare os erros e a calibração no registro. A luz do rádio ajuda a verificar o reparo.",
		"Technician: I lost contact with base. Compare the errors and calibration in the log. The radio light helps verify the repair.")


static func conclusao() -> String:
	return Configuracoes.texto(
		"A frequência da calibração devolveu o sinal. Filtrar registros e preservar as outras opções também ajuda a diagnosticar serviços reais.",
		"The calibration frequency restored the signal. Filtering logs and retaining other settings also helps diagnose real services.")
