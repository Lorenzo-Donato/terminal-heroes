#include "laboratorio/comando_podman.hpp"

#include "nucleo/identificadores.hpp"

#include <stdexcept>
#include <string_view>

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

constexpr std::string_view rotulo = "terminal-heroes=laboratorio";

void exigirImagem(const std::string& imagem) {
    if (!nucleo::imagemValida(imagem)) {
        throw std::invalid_argument("imagem de laboratório inválida");
    }
}

std::string cpus(int milesimos) {
    const std::string fracao = std::to_string(1000 + milesimos % 1000).substr(1);
    return std::to_string(milesimos / 1000) + "." + fracao;
}

} // namespace

std::vector<std::string> argumentosCriar(const EspecificacaoLaboratorio& especificacao) {
    exigirNome(especificacao.nome);
    exigirImagem(especificacao.imagem);
    exigirLimites(especificacao.limites);
    const std::string& host = especificacao.host.empty() ? especificacao.nome : especificacao.host;
    if (!nucleo::hostValido(host)) {
        throw std::invalid_argument("nome de host inválido");
    }
    const Limites& limites = especificacao.limites;
    return {
        std::string(programaPodman),
        "run",
        "--detach",
        "--init",
        "--name=" + especificacao.nome,
        "--hostname=" + host,
        "--network=none",
        "--memory=" + std::to_string(limites.memoriaMiB) + "m",
        "--memory-swap=" + std::to_string(limites.memoriaMiB) + "m",
        "--pids-limit=" + std::to_string(limites.processos),
        "--cpus=" + cpus(limites.milesimosDeCpu),
        "--security-opt=no-new-privileges",
        "--cap-drop=ALL",
        "--cap-add=CHOWN,DAC_OVERRIDE,FOWNER,SETUID,SETGID",
        std::string("--label=") + std::string(rotulo),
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
    std::vector<std::string> argumentos{std::string(programaPodman), "exec"};
    if (interativo) {
        argumentos.emplace_back("--interactive");
        argumentos.emplace_back("--tty");
    }
    argumentos.push_back("--user=" + usuario);
    argumentos.push_back(nome);
    argumentos.insert(argumentos.end(), comando.begin(), comando.end());
    return argumentos;
}

std::vector<std::string> argumentosSessao(const std::string& nome, const std::string& usuario) {
    std::vector<std::string> argumentos = argumentosExecutar(nome, usuario, {"bash", "--login"}, true);
    const auto posicaoDoNome = argumentos.end() - 3; // ..., nome, "bash", "--login"
    argumentos.insert(posicaoDoNome, {"--env=TERM=xterm-256color", "--env=LANG=C.UTF-8"});
    return argumentos;
}

std::vector<std::string> argumentosRemover(const std::string& nome) {
    exigirNome(nome);
    return {std::string(programaPodman), "rm", "--force", "--time=0", nome};
}

std::vector<std::string> argumentosExiste(const std::string& nome) {
    exigirNome(nome);
    return {std::string(programaPodman), "container", "exists", nome};
}

std::vector<std::string> argumentosListar() {
    return {std::string(programaPodman), "ps", "--all", "--filter=label=" + std::string(rotulo), "--format={{.Names}}"};
}

std::vector<std::string> argumentosConstruirImagem(const std::string& tag, const std::string& contexto) {
    exigirImagem(tag);
    if (contexto.empty() || contexto.front() != '/') {
        throw std::invalid_argument("contexto da imagem precisa ser um caminho absoluto");
    }
    return {std::string(programaPodman), "build", "--pull=missing", "--tag=" + tag, contexto};
}

std::vector<std::string> argumentosImagemExiste(const std::string& tag) {
    exigirImagem(tag);
    return {std::string(programaPodman), "image", "exists", tag};
}

} // namespace th::laboratorio
