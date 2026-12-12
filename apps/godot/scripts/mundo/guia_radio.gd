class_name GuiaRadio
extends RefCounted
## Orientações do técnico para consultar na estação e no painel.

static func briefing() -> String:
	return Configuracoes.localizar("Técnico: perdi o contato com a base. Compare os erros e a calibração no registro. A luz do rádio ajuda a verificar o reparo.")


static func conclusao() -> String:
	return Configuracoes.localizar("A frequência da calibração devolveu o sinal. Filtrar registros e preservar as outras opções também ajuda a diagnosticar serviços reais.")
