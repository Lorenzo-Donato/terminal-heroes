class_name TraducoesEstacao
extends RefCounted
## Textos ingleses das interações próprias da estação.

const FALAS := {
	"porta": "Locked. A sign reads: Server room. Authorized access only.",
	"painel": "The panel flashes ACCESS DENIED. The controller cannot read its configuration.",
}
const FALAS_ABERTAS := {
	"porta": "Open. You can go through.",
	"painel": "ACCESS GRANTED. The light is green.",
}
const AURORA := "Aurora · Operations engineering\nI left a script in /srv/antenas/listar.sh. At Editing, copy it to entrega/ and correct the filter to list active antennas. At Review, run the copy and save its output to revisao/relatorio.txt. Read /srv/antenas/README-en.txt for the full brief."
const AURORA_ENTREGUE := "Aurora · Operations engineering\nI received the report. The active antennas are confirmed, and both accounts have signed the delivery."
const BANCADAS := {"pc-edicao": "Editing", "pc-revisao": "Review"}
const FIM := "You fixed everything the station needed! Want to practice again? The CRT opens The Permission Gate, and R in the pause menu resets the mission."
const DICAS := {
	"crt": "E: use the terminal",
	"npc": "E: talk",
	"aurora": "E: talk to Aurora",
	"pc-edicao": "E: use the Editing bench",
	"pc-revisao": "E: use the Review bench",
	"porta": "E: open the door",
	"painel": "E: read the panel",
	"radio": "E: check the radio",
}


static func fala(nome: String, porta_aberta: bool) -> String:
	return str((FALAS_ABERTAS if porta_aberta else FALAS).get(nome, ""))


static func fala_aurora(entregue: bool) -> String:
	return AURORA_ENTREGUE if entregue else AURORA


static func dica(nome: String) -> String:
	return str(DICAS.get(nome, ""))
