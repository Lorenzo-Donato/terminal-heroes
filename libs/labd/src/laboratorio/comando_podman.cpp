#include "laboratorio/comando_podman.hpp"

#include "nucleo/identificadores.hpp"

#include <stdexcept>

namespace th::laboratorio {
namespace {

void exigirNome(const std::string& nome) {
    if (!nucleo::nomeLaboratorioValido(nome)) {
        throw std::invalid_argument("nome de laboratório inválido");
    }
}

void exigirLimites(const Limites& limites) {
    const bool validos = limites.memoriaMiB >= 32 && limites.memoriaMiB <= 4096 && limites.processos >= 16 &&
                         limites.processos <= 4096 && limites.milesimosDeCpu >= 100 &&
                         limites.milesimosDeCpu <= 4000;
    if (!validos) {
        throw std::invalid_argument("limites do laboratório fora do intervalo permitido");
    }
}

std::string cpus(int milesimos) {
    const std::string fracao = std::to_string(1000 + milesimos % 1000).substr(1);
    return std::to_string(milesimos / 1000) + "." + fracao;
}

} // namespace

std::vector<std::string> argumentosCriar(const EspecificacaoLaboratorio& especificacao) {
    exigirNome(especificacao.nome);
    if (!nucleo::imagemValida(especificacao.imagem)) {
        throw std::invalid_argument("imagem de laboratório inválida");
    }
    exigirLimites(especificacao.limites);
    const Limites& limites = especificacao.limites;
    return {
        "podman",
        "run",
        "--detach",
        "--name=" + especificacao.nome,
        "--hostname=" + especificacao.nome,
        "--network=none",
        "--memory=" + std::to_string(limites.memoriaMiB) + "m",
        "--memory-swap=" + std::to_string(limites.memoriaMiB) + "m",
        "--pids-limit=" + std::to_string(limites.processos),
        "--cpus=" + cpus(limites.milesimosDeCpu),
        "--security-opt=no-new-privileges",
        "--cap-drop=ALL",
        "--cap-add=CHOWN,DAC_OVERRIDE,FOWNER,SETUID,SETGID",
        "--label=terminal-heroes=laboratorio",
        especificacao.imagem,
        "sleep",
        "infinity",
    };
}

std::vector<std::string> argumentosExecutar(const std::string& nome, const std::string& usuario,
                                            const std::vector<std::string>& comando, bool interativo) {
    exigirNome(nome);
    if (!nucleo::usuarioValido(usuario)) {
        throw std::invalid_argument("usuário de laboratório inválido");
    }
    if (comando.empty() || comando.front().empty() || comando.front().front() == '-') {
        throw std::invalid_argument("comando de laboratório inválido");
    }
    std::vector<std::string> argumentos{"podman", "exec"};
    if (interativo) {
        argumentos.emplace_back("--interactive");
        argumentos.emplace_back("--tty");
    }
    argumentos.push_back("--user=" + usuario);
    argumentos.push_back(nome);
    argumentos.insert(argumentos.end(), comando.begin(), comando.end());
    return argumentos;
}

std::vector<std::string> argumentosRemover(const std::string& nome) {
    exigirNome(nome);
    return {"podman", "rm", "--force", "--time=0", nome};
}

} // namespace th::laboratorio
