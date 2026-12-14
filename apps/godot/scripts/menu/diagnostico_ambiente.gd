class_name DiagnosticoAmbiente
extends RefCounted
## Diagnóstico de primeira execução: confere labd, WSL (no Windows) e Podman sem usar shell.


static func executar(sistema := OS.get_name(), caminho := ClienteLabd.caminho_padrao(),
		distro := ClienteLabd.distro_do_wsl()) -> Dictionary:
	var cmd := ClienteLabd.comando_diagnostico(sistema, caminho, distro)
	var saida: Array = []
	var codigo := OS.execute(cmd[0], cmd.slice(1), saida, true)
	var texto := "\n".join(saida).strip_edges()
	return interpretar(codigo, texto, sistema, distro)


static func interpretar(codigo: int, saida: String, sistema: String, distro := "") -> Dictionary:
	var linhas := PackedStringArray()
	if sistema == "Windows":
		var alvo := distro if not distro.is_empty() else CatalogoIdiomas.localizar("distribuição padrão")
		linhas.append(CatalogoIdiomas.localizar("WSL: %s") % alvo)
	for bruta in saida.split("\n", false):
		var limpa := bruta.strip_edges()
		if not limpa.is_empty():
			linhas.append(limpa)
	var podman_ok := codigo == 0 and (saida.contains("Backend de contêiner disponível") or saida.contains("podman: /"))
	if podman_ok:
		return {
			"pronto": true,
			"resumo": CatalogoIdiomas.localizar("Ambiente pronto para os laboratórios Linux."),
			"detalhes": linhas,
			"acao": "",
		}
	if codigo == 0:
		return {
			"pronto": false,
			"resumo": CatalogoIdiomas.localizar("labd encontrado, mas o Podman não está disponível."),
			"detalhes": linhas,
			"acao": CatalogoIdiomas.localizar("Instale o Podman rootless e confira /etc/subuid e /etc/subgid."),
		}
	var acao := CatalogoIdiomas.localizar(ClienteLabd.PREPARAR_WSL if sistema == "Windows" else ClienteLabd.INSTALAR)
	return {
		"pronto": false,
		"resumo": CatalogoIdiomas.localizar("Não foi possível iniciar o labd neste ambiente."),
		"detalhes": linhas,
		"acao": acao,
	}
