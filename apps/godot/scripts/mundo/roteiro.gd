class_name Roteiro
extends RefCounted
## IDs estáveis para o save. Cada fala aponta para o locutor e a chave nos catálogos PT e EN.
const ELENCO := {
	"Kernel": ["kernel", "entrada"],
	"Orin": ["elder", "entrada"], "Vera": ["hacker", "entrada"],
	"TUX-01": ["droid", "laboratorio"], "Iris": ["network-technician", "laboratorio"],
	"Mira": ["librarian", "arquivo"], "Nix": ["juvenile", "arquivo"],
	"Pax": ["mailman", "entrada"], "Sudo": ["emperor-security", "servidor"],
}
const ESCOLHAS := {"Vera": ["Mira", "Pax"], "vigilia": ["Nix", "Iris"], "escuta": ["Kernel", "Iris"]}
const CENAS := {
	"mina.chegada": [["Sol", "mina.chegada"], ["Kernel", "mina.experimento"]],
	"mina.fria": [["Sol", "mina.fria"]],
	"mina.calor": [["Sol", "mina.calor"], ["Bruma", "mina.resposta"]],
	"mina.queda": [["Sol", "mina.queda"], ["Bruma", "mina.queda.bruma"]],
	"mina.cha": [["Bruma", "mina.cha"], ["Sol", "mina.obrigado"]],
	"mina.quadro": [["Bruma", "mina.quadro"]],
	"estacao.cofre": [["Mira", "estacao.cofre"]],
	"mina.volta": [["Bruma", "mina.volta"]],
	"night-watch": [["Kernel", "mina.fim"], ["Sol", "mina.futuro"]],
	"log-watch": [["Bruma", "ronda.fim"], ["Kernel", "ronda.futuro"]],
	"service-pulse": [["Sudo", "pulso.fim"], ["Kernel", "pulso.futuro"]],
	"escuta": [["Iris", "escuta.sinal"], ["Kernel", "escuta.turno"]],
	"escuta.Kernel": [["Kernel", "escuta.Kernel"]],
	"escuta.Iris": [["Iris", "escuta.Iris"]],
	"Kernel": [["Kernel", "kernel.visita"]],
	"kernel.disco": [["Kernel", "kernel.disco"], ["Kernel", "kernel.arquivo"]],
	"kernel.cha": [["Kernel", "kernel.cha"], ["Kernel", "kernel.silencio"]],
	"kernel.lume": [["Kernel", "kernel.lume"], ["Kernel", "kernel.confia"]],
	"kernel.amigo": [["Kernel", "kernel.amigo"]],
	"kernel.rede": [["Kernel", "kernel.rede"]],
	"Clank": [["Clank", "rota.inicio"]],
	"signal-route": [["Clank", "rota.resposta"], ["Clank", "rota.fim"]],
	"aula.cpu": [["TUX-01", "aula.cpu.1"], ["Orin", "aula.cpu.2"]],
	"aula.linux": [["TUX-01", "aula.linux.1"], ["Vera", "aula.linux.2"]],
	"aula.servidor": [["Iris", "aula.servidor.1"], ["Aurora", "aula.servidor.2"]],
	"amostra": [["Aurora", "amostra.1"]],
	"Bootstead": [["Orin", "Bootstead.1"], ["Vera", "Bootstead.2"], ["TUX-01", "Bootstead.3"], ["Kernel", "Bootstead.4"], ["Kernel", "kernel.echo"]],
	"first-boot": [["TUX-01", "first-boot.1"], ["Vera", "first-boot.2"]],
	"who-am-i": [["Mira", "who-am-i.1"], ["Pax", "who-am-i.2"]],
	"forgotten-manual": [["Mira", "forgotten-manual.1"], ["Sudo", "forgotten-manual.2"]],
	"home-for-everything": [["Nix", "home-for-everything.1"], ["Vera", "home-for-everything.2"]],
	"before-the-storm": [["Iris", "before-the-storm.1"], ["Orin", "before-the-storm.2"]],
	"silent-radio": [["Nix", "silent-radio.1"], ["Sudo", "silent-radio.2"], ["Mira", "silent-radio.3"]],
	"registro.Sudo": [["Sudo", "registro.Sudo.1"]],
	"registro.Mira": [["Mira", "registro.Mira.1"]],
	"permission-gate": [["Sudo", "permission-gate.1"], ["Orin", "permission-gate.2"], ["Nix", "permission-gate.3"]],
	"two-penguin-review": [["Aurora", "two-penguin-review.1"]],
	"Orin": [["Orin", "Orin.1"]],
	"Vera": [["Vera", "Vera.1"]],
	"Mira": [["Mira", "Mira.1"]],
	"Pax": [["Pax", "Pax.1"]],
	"rota.Mira": [["Mira", "rota.Mira.1"]],
	"rota.Pax": [["Pax", "rota.Pax.1"]],
	"Nix": [["Nix", "Nix.1"]],
	"vigilia": [["Aurora", "vigilia.1"]],
	"chave.Nix": [["Nix", "chave.Nix.1"]],
	"chave.Iris": [["Iris", "chave.Iris.1"]],
	"carta": [["Nix", "carta.1"], ["TUX-01", "carta.2"]],
	"TUX-01": [["TUX-01", "TUX-01.1"]],
	"Iris": [["Iris", "Iris.1"]],
	"Sudo": [["Sudo", "Sudo.1"]],
	"sinal": [["Kernel", "sinal.1"]],
	"retorno": [["Iris", "retorno.1"]],
	"queda": [["Iris", "queda.1"]],
}


static func fala(chave: String) -> String:
	var padrao := CatalogoIdiomas.texto("pt", "teatro", chave, "")
	return CatalogoIdiomas.texto(CatalogoIdiomas.idioma_ativo, "teatro", chave, padrao)


static func rota(memoria: Dictionary) -> String:
	var guia := str(memoria.get("Vera", ""))
	if guia.is_empty():
		return fala("carta_vera")
	if not memoria.has("rota." + guia):
		return fala("carta_mira") if guia == "Mira" else fala("carta_pax")
	if not memoria.has("carta"):
		return fala("carta_nix")
	return fala("mapa_guia") % guia


static func escuta_pendente(memoria: Dictionary) -> bool:
	return not memoria.has("escuta") and (memoria.has("queda") or memoria.has("kernel.lume"))


static func encontro(nome: String, memoria: Dictionary, radio_ativo := false) -> String:
	var guia := str(memoria.get("Vera", ""))
	if nome == "Kernel":
		var resposta := "escuta." + str(memoria.get("escuta", ""))
		if memoria.has("escuta") and resposta in CENAS and not memoria.has(resposta):
			return resposta
		if radio_ativo and escuta_pendente(memoria):
			return "escuta"
		if memoria.has("signal-route") and not memoria.has("kernel.rede"):
			return "kernel.rede"
		if memoria.has("kernel.lume") and not memoria.has("kernel.amigo"):
			return "kernel.amigo"
	if nome == "Nix" and nome == memoria.get("vigilia"):
		return "chave." + nome
	if nome == guia:
		return "rota." + guia
	if nome == "Nix" and memoria.has("rota." + guia):
		return "carta"
	return nome


static func boletim(memoria: Dictionary, pc: String, revisao: bool) -> String:
	var mensagem := rota(memoria)
	if memoria.has("vigilia"):
		return mensagem + "\n" + fala("chave") % memoria.vigilia
	if memoria.has("carta"):
		if revisao:
			return mensagem + "\n" + fala("relatorio")
		match pc:
			"pc-edicao":
				return fala("edicao")
			"pc-revisao":
				return fala("revisao")
			_:
				return mensagem + "\n" + fala("revisar_antenas")
	return mensagem


static func diario(memoria: Dictionary, revisao: bool) -> String:
	var linhas := PackedStringArray([boletim(memoria, "crt", revisao)])
	if memoria.has("carta"):
		linhas.append(fala("mapa_postal"))
	if memoria.has("escuta"):
		linhas.append(fala("escuta.diario") % memoria.escuta)
	elif escuta_pendente(memoria):
		linhas.append(fala("escuta.convite"))
	if memoria.has("kernel.lume"):
		linhas.append(fala("kernel.caderno"))
	if memoria.has("mina.cha"):
		linhas.append(fala("mina.lembranca"))
	if memoria.has("mina.quadro"):
		linhas.append(fala("mina.quadro.diario"))
	if memoria.has("estacao.cofre"):
		linhas.append(fala("estacao.cofre.diario"))
	for id in ELENCO.keys() + ["Aurora", "Clank", "Sol", "Bruma"]:
		var pontos := memoria.values().count(id)
		if pontos > 0:
			linhas.append("%s  ♥ %d" % [id, pontos])
	return "\n".join(linhas)
