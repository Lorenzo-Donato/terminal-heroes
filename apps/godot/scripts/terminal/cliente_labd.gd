class_name ClienteLabd
extends Node
## Inicia o labd como processo filho ("labd servir") e conversa por stdin/stdout.
## Só a Godot e o labd enxergam esse canal: nenhum socket aberto na máquina.

signal mensagem_recebida(mensagem: Dictionary)
signal desconectado(motivo: String)

const LABD_NO_WSL := ".local/share/terminal-heroes/labd"
const PREPARAR_WSL := "o terminal ainda não foi preparado neste Windows. Rode \"Atualizar Terminal Heroes\" (o instalador) e tente de novo."
const INSTALAR := "o labd não está instalado. Rode o instalador do Terminal Heroes (instalar.sh) e tente de novo."

## Linhas de histórico por terminal (labd servir --historico). Configuracoes aplica.
const HISTORICO_PADRAO := 10000
const MAXIMA_REVISAO := 0xffffffff # uint32 no labd
static var historico := HISTORICO_PADRAO

var _canal: FileAccess
var _erros: FileAccess
var _pid := -1
var _pendente := PackedByteArray()
var _no_wsl := false
var _respondeu := false
var _aceita_encerramento := false
var _aguardando_encerramento := false
var _ultima_revisao_validacao := 0
var campanha := ""
var progresso_da_campanha: Progresso


## Caminho do labd: variável TH_LABD, ou o padrão de cada sistema. No Windows o labd roda dentro do
## WSL (ADR 0011), e um caminho que não termina em .exe é um caminho do Linux, relativo à pasta do
## usuário.
static func caminho_padrao() -> String:
	var definido := OS.get_environment("TH_LABD")
	if not definido.is_empty():
		return definido
	if OS.get_name() == "Windows":
		return LABD_NO_WSL
	return caminho_linux(OS.get_environment("HOME"), OS.has_feature("template"))


## No Linux: o jogo exportado usa o labd que o instalador põe em ~/.local/share/terminal-heroes;
## no editor, o labd compilado no repositório, se existir.
static func caminho_linux(casa: String, exportado: bool) -> String:
	var do_repositorio := ProjectSettings.globalize_path("res://").path_join("../../build/libs/labd/labd").simplify_path()
	if casa.is_empty() or (not exportado and FileAccess.file_exists(do_repositorio)):
		return do_repositorio
	return casa.path_join(LABD_NO_WSL)


## A distribuição do WSL onde o labd mora: TH_WSL_DISTRO ou a que o instalador escolheu e gravou ao
## lado da pasta do jogo (%LOCALAPPDATA%\TerminalHeroes\wsl-distro). Vazio: a padrão do WSL, que
## pode ser a do Docker Desktop e não ter o labd.
static func distro_do_wsl(pasta_do_jogo := OS.get_executable_path().get_base_dir()) -> String:
	var definida := OS.get_environment("TH_WSL_DISTRO")
	if not definida.is_empty():
		return definida
	var arquivo := pasta_do_jogo.path_join("../wsl-distro").simplify_path()
	if not FileAccess.file_exists(arquivo):
		return ""
	var nome := FileAccess.get_file_as_string(arquivo).strip_edges()
	# Só o nome de uma distribuição: nada que vire outro argumento do wsl.exe.
	return nome if nome.is_valid_filename() and not nome.begins_with("-") and nome.length() <= 64 else ""


## O labd deste caminho roda dentro do WSL?
static func pelo_wsl(sistema: String, caminho: String) -> bool:
	return sistema == "Windows" and caminho.get_extension().to_lower() != "exe"


## Programa e argumentos que iniciam o labd, sempre como vetor, sem shell no meio.
static func comando(sistema: String, caminho: String, distro := "", linhas := HISTORICO_PADRAO, identidade := "") -> PackedStringArray:
	# Só manda --historico fora do padrão: um labd antigo, que não conhece a opção, continua abrindo.
	var servir := PackedStringArray(["servir"])
	if not identidade.is_empty():
		servir.append_array(["--campanha", identidade])
	if linhas != HISTORICO_PADRAO:
		servir.append_array(["--historico", str(linhas)])
	return _comando_labd(sistema, caminho, distro, servir)


static func comando_descarte(sistema: String, caminho: String, distro: String, identidade: String) -> PackedStringArray:
	return _comando_labd(sistema, caminho, distro, PackedStringArray(["campanha", "remover", identidade]))


static func comando_diagnostico(sistema: String, caminho: String, distro := "") -> PackedStringArray:
	return _comando_labd(sistema, caminho, distro, PackedStringArray(["--diagnostico"]))


static func _comando_labd(sistema: String, caminho: String, distro: String, argumentos: PackedStringArray) -> PackedStringArray:
	if not pelo_wsl(sistema, caminho):
		return PackedStringArray([caminho]) + argumentos
	var partes := PackedStringArray(["wsl.exe"])
	if not distro.is_empty():
		partes.append_array(["--distribution", distro])
	partes.append_array(["--cd", "~", "--exec", caminho])
	partes.append_array(argumentos)
	return partes


func iniciar(caminho: String = caminho_padrao()) -> bool:
	encerrar()
	if progresso_da_campanha != null and not progresso_da_campanha.ainda_no_slot():
		desconectado.emit(CatalogoIdiomas.localizar("O save foi substituído ou apagado. Volte ao menu."))
		return false
	_respondeu = false
	_no_wsl = pelo_wsl(OS.get_name(), caminho)
	if not _no_wsl and not FileAccess.file_exists(caminho):
		desconectado.emit(CatalogoIdiomas.localizar(INSTALAR) + CatalogoIdiomas.localizar(" (procurei em %s)") % caminho)
		return false
	if _no_wsl:
		OS.set_environment("WSL_UTF8", "1") # os erros do wsl.exe vêm em UTF-16 sem isto
	var partes := comando(OS.get_name(), caminho, distro_do_wsl(), historico, campanha)
	var processo := OS.execute_with_pipe(partes[0], partes.slice(1), false)
	if processo.is_empty():
		desconectado.emit((CatalogoIdiomas.localizar(PREPARAR_WSL) if _no_wsl else
			CatalogoIdiomas.localizar("não foi possível iniciar o labd")))
		return false
	_canal = processo["stdio"]
	_erros = processo["stderr"]
	_pid = processo["pid"]
	enviar(ProtocoloLabd.ola())
	return true


func conectado() -> bool:
	return _pid > 0 and OS.is_process_running(_pid)


func enviar(mensagem: Dictionary) -> void:
	if _canal == null:
		return
	_canal.store_string(ProtocoloLabd.codificar(mensagem))
	_canal.flush()


func _process(_delta: float) -> void:
	if _canal == null:
		return
	_ler_disponivel()
	if not conectado():
		_ler_disponivel() # o que chegou entre a última leitura e o fim do processo
		var motivo := "o labd terminou"
		var erro := _erros.get_buffer(1 << 14).get_string_from_utf8().strip_edges()
		if not erro.is_empty():
			motivo += ": " + erro
		if _no_wsl and not _respondeu:
			motivo = CatalogoIdiomas.localizar(PREPARAR_WSL) + (" (" + erro + ")" if not erro.is_empty() else "")
		_encerrar(motivo)


func _ler_disponivel() -> void:
	var bloco := _canal.get_buffer(1 << 20)
	if bloco.is_empty():
		return
	_pendente.append_array(bloco)
	# find() percorre os bytes em C++: uma grade de 100 KB não vira 100 mil iterações de GDScript.
	var inicio := 0
	var fim := _pendente.find(10, inicio)
	while fim >= 0:
		_entregar(_pendente.slice(inicio, fim).get_string_from_utf8())
		inicio = fim + 1
		fim = _pendente.find(10, inicio)
	if inicio > 0:
		_pendente = _pendente.slice(inicio)


func _entregar(linha: String) -> void:
	var mensagem := ProtocoloLabd.decodificar(linha)
	if mensagem.is_empty():
		return
	if mensagem.get("tipo", "") == "validacao" and not _aceitar_revisao(mensagem):
		return
	_respondeu = true
	if mensagem.get("tipo") == "ola":
		_aceita_encerramento = mensagem.get("encerramento", false) == true
	mensagem_recebida.emit(mensagem)


## Um labd antigo envia todas as validações sem revisão. Um novo as numera por conexão.
func _aceitar_revisao(mensagem: Dictionary) -> bool:
	if not mensagem.has("revisao"):
		return _ultima_revisao_validacao == 0
	var valor: Variant = mensagem["revisao"]
	if not (valor is int or valor is float):
		return false
	var revisao := float(valor)
	if not is_finite(revisao) or revisao != floorf(revisao) or revisao > MAXIMA_REVISAO:
		return false
	if revisao <= _ultima_revisao_validacao:
		return false
	_ultima_revisao_validacao = int(revisao)
	return true


func _encerrar(motivo: String) -> void:
	encerrar()
	desconectado.emit(motivo)


## Encerra o labd, se estiver rodando, sem avisar ninguém.
func encerrar() -> void:
	if conectado():
		if _aceita_encerramento and _canal != null:
			enviar(ProtocoloLabd.encerrar())
		else:
			OS.kill(_pid)
	if _canal != null:
		_canal.close()
	_canal = null
	_erros = null
	_pid = -1
	_pendente.clear()
	_ultima_revisao_validacao = 0
	_aceita_encerramento = false


func encerrar_e_aguardar() -> bool:
	if _aguardando_encerramento:
		return false
	_aguardando_encerramento = true
	var pid := _pid
	encerrar()
	var limite := Time.get_ticks_msec() + 35000
	while pid > 0 and OS.is_process_running(pid) and Time.get_ticks_msec() < limite:
		await get_tree().process_frame
	_aguardando_encerramento = false
	return true


func _exit_tree() -> void:
	encerrar()
