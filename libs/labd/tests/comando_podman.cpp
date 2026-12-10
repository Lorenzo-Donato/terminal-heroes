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
    conferir(contem(argumentos, "--read-only") && contem(argumentos, "--read-only-tmpfs=false"), "raiz só leitura");
    conferir(contem(argumentos, "--tmpfs=/home:rw,nosuid,nodev,size=128m,mode=755") &&
                 contem(argumentos, "--tmpfs=/srv:rw,nosuid,nodev,size=128m,mode=755") &&
                 contem(argumentos, "--tmpfs=/tmp:rw,nosuid,nodev,size=128m,mode=1777") &&
                 contem(argumentos, "--tmpfs=/var/tmp:rw,nosuid,nodev,size=128m,mode=1777") &&
                 contem(argumentos, "--tmpfs=/run:rw,nosuid,nodev,size=16m,mode=755"),
             "áreas graváveis com teto de disco");
    const auto posImagem = std::find(argumentos.begin(), argumentos.end(), "localhost/th/lab:0.1");
    conferir(posImagem != argumentos.end() && std::none_of(posImagem, argumentos.end(), [](const std::string& a) {
                 return a.rfind("--", 0) == 0;
             }), "nenhuma opção depois da imagem");

    Limites meia{128, 64, 500};
    conferir(contem(argumentosCriar({"th-x", "lab:1", meia}), "--cpus=0.500"), "meia CPU formatada");

    conferir(lanca([] { argumentosCriar({"x", "lab:1", {}}); }), "nome inválido lança");
    conferir(lanca([] { argumentosCriar({"th-x", "--privileged", {}}); }), "imagem inválida lança");
    conferir(lanca([] { argumentosCriar({"th-x", "lab:1", {0, 128, 1000}}); }), "memória zero lança");
    conferir(lanca([] { argumentosCriar({"th-x", "lab:1", {256, 100000, 1000}}); }), "processos demais lança");
    conferir(lanca([] { argumentosCriar({"th-x", "lab:1", {256, 128, 1000, 4}}); }), "disco pequeno demais lança");
    conferir(lanca([] { argumentosCriar({"th-x", "lab:1", {256, 128, 1000, 1 << 20}}); }), "disco grande demais lança");
    conferir(contem(argumentosCriar({"th-x", "lab:1", {256, 128, 1000, 32}}), "--tmpfs=/tmp:rw,nosuid,nodev,size=32m,mode=1777"),
             "teto de disco configurável");
}

// Tetos fixos e o que nunca pode aparecer na criação do laboratório.
void endurecimento() {
    using namespace th::laboratorio;
    const auto argumentos = argumentosCriar({"th-x", "lab:1", {}});
    conferir(contem(argumentos, "--ulimit=nofile=1024:1024"), "descritores abertos limitados");
    conferir(contem(argumentos, "--ulimit=core=0:0"), "sem core dump");
    conferir(!algumComeca(argumentos, "--security-opt=seccomp") && !algumComeca(argumentos, "--security-opt=label=disable") &&
                 !algumComeca(argumentos, "--security-opt=apparmor=unconfined") && !algumComeca(argumentos, "--userns=host") &&
                 !algumComeca(argumentos, "--pid=host") && !algumComeca(argumentos, "--ipc=host") &&
                 !algumComeca(argumentos, "--uts=host") && !algumComeca(argumentos, "--device"),
             "seccomp, SELinux e AppArmor padrão; nenhum namespace nem dispositivo do host");
}

void rootlessERotulo() {
    using namespace th::laboratorio;
    conferir(rootlessConfirmado("true 0:1000 1:100000\n"), "rootless com mapa de UIDs");
    conferir(rootlessConfirmado("true 0:30033 1:100000"), "outro UID do host");
    conferir(!rootlessConfirmado("false"), "rootful recusado");
    conferir(!rootlessConfirmado("false 0:1000 1:100000"), "o Podman dizendo que não é rootless vale");
    conferir(!rootlessConfirmado("true"), "sem mapa de UIDs recusado");
    conferir(!rootlessConfirmado("true 0:0 1:100000"), "root do contêiner como root do host recusado");
    conferir(!rootlessConfirmado("true 0:1000 1:0"), "algum UID virando root do host recusado");
    conferir(!rootlessConfirmado("true 1:100000"), "root do contêiner sem mapa recusado");
    conferir(!rootlessConfirmado("true 0:1000 x"), "saída estranha recusada");
    conferir(!rootlessConfirmado("true 0:-1"), "UID negativo recusado");
    conferir(!rootlessConfirmado(""), "saída vazia recusada");
    const auto ambiente = argumentosAmbiente();
    conferir(ambiente.at(1) == "info" && ambiente.back().find("Rootless") != std::string::npos, "info com Rootless e UIDMap");

    const std::string id(64, 'f');
    conferir(lerInspecao(id + " laboratorio\n").doJogo, "contêiner do jogo");
    conferir(lerInspecao(id + " laboratorio\n").id == id, "ID lido");
    conferir(!lerInspecao(id + " <no value>").doJogo, "sem rótulo não é do jogo");
    conferir(!lerInspecao(id).doJogo, "rótulo vazio não é do jogo");
    conferir(!lerInspecao(id + " laboratorio extra").doJogo, "rótulo com espaço não é do jogo");
    conferir(lanca([] { (void)lerInspecao("th-gate laboratorio"); }), "inspect sem ID lança");
    conferir(lanca([] { (void)lerInspecao(""); }), "inspect vazio lança");
    const auto inspecionar = argumentosInspecionar("th-gate");
    conferir(inspecionar.at(2) == "inspect" && inspecionar.back() == "th-gate", "inspect pelo nome");
    conferir(lanca([] { (void)argumentosInspecionar("--all"); }), "inspect com nome inválido lança");
    conferir(argumentosRemoverPorId(id).back() == id, "remove pelo ID");
    conferir(lanca([] { (void)argumentosRemoverPorId("th-gate"); }), "remover por ID exige ID");
    conferir(lanca([] { (void)argumentosRemoverPorId(std::string(64, 'G')); }), "ID só hexadecimal minúsculo");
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
    auto revisor = esperado;
    revisor[4] = "--user=visitante";
    revisor.insert(revisor.begin() + 7, "--workdir=/");
    conferir(th::laboratorio::argumentosSessao("th-gate", "visitante") == revisor,
             "uma conta diferente começa fora do home do penguin");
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
    endurecimento();
    rootlessERotulo();
    executar();
    sessao();
    consultasEImagem();
    return th::teste::encerrar("comando_podman");
}
