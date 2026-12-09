#include "laboratorio/comando_podman.hpp"
#include "nucleo/identificadores.hpp"

#include "verificacao.hpp"

#include <algorithm>
#include <cstdlib>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {

using th::teste::conferir;
using th::teste::lanca;

bool contem(const std::vector<std::string>& argumentos, const std::string& valor) {
    return std::find(argumentos.begin(), argumentos.end(), valor) != argumentos.end();
}

bool algumComeca(const std::vector<std::string>& argumentos, const std::string& prefixo) {
    return std::any_of(argumentos.begin(), argumentos.end(),
                       [&](const std::string& a) { return a.rfind(prefixo, 0) == 0; });
}

void identificadores() {
    using namespace th::nucleo;
    conferir(nomeLaboratorioValido("th-permission-gate"), "nome comum aceito");
    conferir(!nomeLaboratorioValido("permission-gate"), "nome sem prefixo recusado");
    conferir(!nomeLaboratorioValido("th-"), "nome vazio recusado");
    conferir(!nomeLaboratorioValido("th--x"), "hífen no início recusado");
    conferir(!nomeLaboratorioValido("th-Gate"), "maiúscula recusada");
    conferir(hostValido("antarctica") && hostValido("srv-01"), "hosts comuns aceitos");
    conferir(!hostValido("") && !hostValido("-x") && !hostValido("x-") && !hostValido("Polo") && !hostValido("a.b"),
             "hosts inválidos recusados");
    conferir(!hostValido(std::string(64, 'a')), "host com mais de 63 caracteres recusado");
    conferir(!nomeLaboratorioValido("th-a;rm -rf ~"), "metacaracteres recusados");
    conferir(!nomeLaboratorioValido("th-" + std::string(41, 'a')), "nome longo recusado");

    conferir(usuarioValido("engenheiro") && usuarioValido("_svc") && usuarioValido("op-1"), "usuários comuns");
    conferir(!usuarioValido("") && !usuarioValido("1abc") && !usuarioValido("-u") && !usuarioValido("root:0"),
             "usuários inválidos");
    conferir(!usuarioValido(std::string(33, 'a')), "usuário longo recusado");

    conferir(imagemValida("localhost/terminal-heroes/lab-debian:0.1"), "imagem local aceita");
    conferir(imagemValida("docker.io/library/debian@sha256:abc123"), "imagem por digest aceita");
    conferir(!imagemValida("--privileged") && !imagemValida("/etc/passwd") && !imagemValida("debian bash"),
             "imagens perigosas recusadas");
}

void criar() {
    using namespace th::laboratorio;
    const EspecificacaoLaboratorio especificacao{"th-permission-gate", "localhost/th/lab:0.1", {}};
    const auto argumentos = argumentosCriar(especificacao);

    conferir(argumentos.at(0) == "podman" && argumentos.at(1) == "run", "começa com podman run");
    conferir(contem(argumentos, "--network=none"), "sem rede");
    conferir(contem(argumentos, "--security-opt=no-new-privileges"), "no-new-privileges");
    conferir(contem(argumentos, "--cap-drop=ALL"), "derruba todas as capacidades");
    conferir(contem(argumentos, "--init"), "init reaproveita processos órfãos");
    conferir(contem(argumentos, "--hostname=th-permission-gate"), "host padrão é o nome do laboratório");
    EspecificacaoLaboratorio comHost = especificacao;
    comHost.host = "antarctica";
    conferir(contem(argumentosCriar(comHost), "--hostname=antarctica"), "host do jogo no prompt");
    comHost.host = "Polo Sul";
    conferir(th::teste::lanca([&] { (void)argumentosCriar(comHost); }), "host inválido recusado");
    conferir(contem(argumentos, "--label=terminal-heroes=laboratorio"), "rótulo para limpeza de órfãos");
    conferir(contem(argumentos, "--memory=256m") && contem(argumentos, "--memory-swap=256m"), "memória limitada");
    conferir(contem(argumentos, "--pids-limit=128"), "processos limitados");
    conferir(contem(argumentos, "--cpus=1.000"), "CPU limitada");
    conferir(!algumComeca(argumentos, "--volume") && !algumComeca(argumentos, "-v") &&
                 !algumComeca(argumentos, "--mount"),
             "nenhum volume do host");
    conferir(!algumComeca(argumentos, "--privileged") && !algumComeca(argumentos, "--network=host"),
             "nunca privilegiado nem rede do host");

    Limites meia{128, 64, 500};
    conferir(contem(argumentosCriar({"th-x", "lab:1", meia}), "--cpus=0.500"), "meia CPU formatada");

    conferir(lanca([] { argumentosCriar({"x", "lab:1", {}}); }), "nome inválido lança");
    conferir(lanca([] { argumentosCriar({"th-x", "--privileged", {}}); }), "imagem inválida lança");
    conferir(lanca([] { argumentosCriar({"th-x", "lab:1", {0, 128, 1000}}); }), "memória zero lança");
    conferir(lanca([] { argumentosCriar({"th-x", "lab:1", {256, 100000, 1000}}); }), "processos demais lança");
}

void executar() {
    using namespace th::laboratorio;
    const auto interativo = argumentosExecutar("th-gate", "penguin", {"bash", "-l"}, true);
    const std::vector<std::string> esperado{"podman", "exec", "--interactive", "--tty",
                                            "--user=penguin", "th-gate", "bash", "-l"};
    conferir(interativo == esperado, "exec interativo monta PTY como o usuário");

    const auto validacao = argumentosExecutar("th-gate", "operador", {"test", "-r", "/srv/porta.conf"}, false);
    conferir(!contem(validacao, "--tty"), "validação não pede PTY");
    conferir(validacao.back() == "/srv/porta.conf", "argumentos com caminho preservados sem shell");

    const auto espacos = argumentosExecutar("th-gate", "operador", {"cat", "nome com espaço; rm -rf /"}, false);
    conferir(espacos.back() == "nome com espaço; rm -rf /", "argumento continua um só, sem interpretação");

    conferir(lanca([] { argumentosExecutar("th-gate", "root:0", {"id"}, false); }), "usuário inválido lança");
    conferir(lanca([] { argumentosExecutar("th-gate", "penguin", {}, false); }), "comando vazio lança");
    conferir(lanca([] { argumentosExecutar("th-gate", "penguin", {"--privileged"}, false); }),
             "comando como opção lança");

    const std::vector<std::string> remover{"podman", "rm", "--force", "--time=0", "th-gate"};
    conferir(argumentosRemover("th-gate") == remover, "remoção imediata");
    conferir(lanca([] { argumentosRemover("../x"); }), "remoção com nome inválido lança");
}

void sessao() {
    const auto a = th::laboratorio::argumentosSessao("th-gate", "penguin");
    const std::vector<std::string> esperado{"podman", "exec", "--interactive", "--tty", "--user=penguin",
                                            "--env=TERM=xterm-256color", "--env=LANG=C.UTF-8", "th-gate", "bash",
                                            "--login"};
    conferir(a == esperado, "sessão: shell de login com PTY, TERM e usuário");
    conferir(th::teste::lanca([] { (void)th::laboratorio::argumentosSessao("th-gate", "pen guin"); }),
             "sessão: usuário inválido");
    conferir(th::teste::lanca([] { (void)th::laboratorio::argumentosSessao("gate", "penguin"); }),
             "sessão: nome inválido");
}

void consultasEImagem() {
    using namespace th::laboratorio;
    const std::vector<std::string> existe{"podman", "container", "exists", "th-gate"};
    conferir(argumentosExiste("th-gate") == existe, "existe usa container exists");
    const auto listar = argumentosListar();
    conferir(contem(listar, "--filter=label=terminal-heroes=laboratorio"), "listar filtra pelo rótulo do jogo");

    const auto build = argumentosConstruirImagem("localhost/th/lab:0.1", "/srv/th/lab-debian");
    conferir(build.at(1) == "build" && build.back() == "/srv/th/lab-debian", "build com contexto absoluto");
    conferir(lanca([] { argumentosConstruirImagem("lab:1", "relativo/dir"); }), "contexto relativo lança");
    conferir(lanca([] { argumentosConstruirImagem("lab:1", "--file=/etc/shadow"); }), "contexto como opção lança");
    conferir(lanca([] { argumentosImagemExiste("--all"); }), "imagem como opção lança");
}

} // namespace

int main() {
    identificadores();
    criar();
    executar();
    sessao();
    consultasEImagem();
    return th::teste::encerrar("comando_podman");
}
