#include "laboratorio/comando_podman.hpp"

#include "nucleo/identificadores.hpp"

#include <sstream>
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
                         limites.milesimosDeCpu <= 4000 && limites.discoMiB >= 16 && limites.discoMiB <= 2048;
    if (!validos) {
        throw std::invalid_argument("limites do laboratório fora do intervalo permitido");
    }
}

const std::string rotulo = std::string(chaveRotulo) + "=" + std::string(valorRotulo);

bool idValido(std::string_view id) {
    return id.size() == 64 && id.find_first_not_of("0123456789abcdef") == std::string_view::npos;
}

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
    std::vector<std::string> argumentos{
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
        // Descritores abertos e core dumps com teto fixo (o jogador não sobe o limite rígido).
        "--ulimit=nofile=" + std::to_string(descritoresAbertos) + ":" + std::to_string(descritoresAbertos),
        "--ulimit=core=0:0",
        "--label=" + rotulo,
        "--read-only",
        "--read-only-tmpfs=false",
        "--tmpfs=/run:rw,nosuid,nodev,size=16m,mode=755",
    };
    // Teto de bytes por área. Inodes: o Podman 4.9 não aceita nr_inodes no --tmpfs; cada inode de
    // tmpfs é memória do kernel cobrada do cgroup do laboratório, então --memory também os limita
    // (conferido em integracao_seguranca).
    for (std::string_view area : areasGravaveis) {
        const std::string modo = area.find("tmp") != std::string_view::npos ? "1777" : "755";
        argumentos.push_back("--tmpfs=" + std::string(area) + ":rw,nosuid,nodev,size=" +
                             std::to_string(limites.discoMiB) + "m,mode=" + modo);
    }
    argumentos.insert(argumentos.end(), {especificacao.imagem, "sleep", "infinity"});
    return argumentos;
}

std::vector<std::string> argumentosExecutar(const std::string& nome, const std::string& usuario,
                                            const std::vector<std::string>& comando, bool interativo, bool naRaiz) {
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
    if (naRaiz) { argumentos.emplace_back("--workdir=/"); }
    argumentos.push_back(nome);
    argumentos.insert(argumentos.end(), comando.begin(), comando.end());
    return argumentos;
}

std::vector<std::string> argumentosSessao(const std::string& nome, const std::string& usuario) {
    std::vector<std::string> argumentos = argumentosExecutar(nome, usuario, {"bash", "--login"}, true);
    const auto posicaoDoNome = argumentos.end() - 3; // ..., nome, "bash", "--login"
    argumentos.insert(posicaoDoNome, {"--env=TERM=xterm-256color", "--env=LANG=C.UTF-8"});
    if (usuario != "penguin") {
        argumentos.insert(argumentos.end() - 3, "--workdir=/");
    }
    return argumentos;
}

std::vector<std::string> argumentosRemover(const std::string& nome) {
    exigirNome(nome);
    return {std::string(programaPodman), "rm", "--force", "--time=0", nome};
}

std::vector<std::string> argumentosRemoverPorId(const std::string& id) {
    if (!idValido(id)) {
        throw std::invalid_argument("ID de contêiner inválido");
    }
    return {std::string(programaPodman), "rm", "--force", "--time=0", id};
}

std::vector<std::string> argumentosInspecionar(const std::string& nome) {
    exigirNome(nome);
    return {std::string(programaPodman), "container", "inspect",
            "--format={{.Id}} {{index .Config.Labels \"" + std::string(chaveRotulo) + "\"}}", nome};
}

std::vector<std::string> argumentosRodando(const std::string& nome) {
    exigirNome(nome);
    // Depois de "true"/"false", o estado legível: diz por que um laboratório parou (OOM, código de saída).
    return {std::string(programaPodman), "container", "inspect",
            "--format={{.State.Running}} {{.State.Status}} oom={{.State.OOMKilled}} saida={{.State.ExitCode}}", nome};
}

Inspecao lerInspecao(std::string_view saida) {
    std::istringstream entrada{std::string(saida)};
    Inspecao inspecao;
    std::string valor;
    entrada >> inspecao.id >> valor;
    if (!idValido(inspecao.id)) {
        throw std::invalid_argument("saída do inspect sem ID válido");
    }
    std::string sobra;
    inspecao.doJogo = valor == valorRotulo && !(entrada >> sobra);
    return inspecao;
}

std::vector<std::string> argumentosAmbiente() {
    return {std::string(programaPodman), "info",
            "--format={{.Host.Security.Rootless}}{{range .Host.IDMappings.UIDMap}} {{.ContainerID}}:{{.HostID}}{{end}}"};
}

bool rootlessConfirmado(std::string_view saida) {
    std::istringstream entrada{std::string(saida)};
    std::string rootless;
    entrada >> rootless;
    bool rootDoContainerMapeado = false;
    for (std::string par; entrada >> par;) {
        const std::size_t doisPontos = par.find(':');
        if (doisPontos == std::string::npos) {
            return false;
        }
        const std::string container = par.substr(0, doisPontos);
        const std::string host = par.substr(doisPontos + 1);
        if (host.empty() || host.find_first_not_of("0123456789") != std::string::npos || host.front() == '0') {
            return false; // algum UID do contêiner viraria o root do host (ou a saída é estranha)
        }
        rootDoContainerMapeado = rootDoContainerMapeado || container == "0";
    }
    return rootless == "true" && rootDoContainerMapeado;
}

std::vector<std::string> argumentosExiste(const std::string& nome) {
    exigirNome(nome);
    return {std::string(programaPodman), "container", "exists", nome};
}

std::vector<std::string> argumentosListar() {
    return {std::string(programaPodman), "ps", "--all", "--filter=label=" + rotulo, "--format={{.Names}}"};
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
