// Teste de integração com o Podman real (ADR 0006: semântica de Linux se testa em Linux real).
// Sai com 77 (ignorado pelo CTest) quando o Podman não está instalado.
#include "laboratorio/laboratorio_podman.hpp"
#include "processo/executor_posix.hpp"
#include "verificacao.hpp"

#include <chrono>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <string>
#include <unistd.h>

#ifndef TH_CONTEXTO_IMAGEM
#error "TH_CONTEXTO_IMAGEM precisa apontar para environments/lab-debian"
#endif

namespace {

using namespace std::chrono_literals;
using th::laboratorio::LaboratorioPodman;
using th::nucleo::ResultadoProcesso;
using th::teste::conferir;

const std::string imagem{th::laboratorio::imagemPadrao};
const std::string nomeLab = "th-integracao-" + std::to_string(::getpid());

bool podmanDisponivel(th::processo::ExecutorPosix& executor) {
    th::nucleo::PedidoProcesso pedido;
    pedido.argumentos = {"podman", "--version"};
    return executor.executar(pedido).sucesso();
}

ResultadoProcesso como(LaboratorioPodman& lab, const std::string& usuario, std::vector<std::string> comando) {
    return lab.executar({usuario, std::move(comando), {}, 30s});
}

std::string conteudo(LaboratorioPodman& lab, const std::string& arquivo) {
    const ResultadoProcesso r = como(lab, "root", {"cat", arquivo});
    return r.codigo == 0 ? r.saida : std::string{};
}

void identidade(LaboratorioPodman& lab) {
    conferir(como(lab, "penguin", {"id", "-un"}).saida == "penguin\n", "comando roda como penguin");
    conferir(como(lab, "penguin", {"sh", "-c", "echo x >> /etc/passwd"}).codigo != 0,
             "penguin não altera /etc/passwd");
}

void isolamento(LaboratorioPodman& lab) {
    conferir(como(lab, "penguin", {"ls", "/sys/class/net"}).saida == "lo\n", "só loopback: sem rede");
    conferir(como(lab, "penguin", {"grep", "-q", "NoNewPrivs:\t1", "/proc/self/status"}).codigo == 0,
             "no-new-privileges ativo");

    const std::filesystem::path marca = std::filesystem::temp_directory_path() / ("th-marca-" + nomeLab);
    std::ofstream(marca) << "host";
    conferir(como(lab, "root", {"test", "-e", marca.string()}).codigo == 1, "arquivo do host invisível");
    std::filesystem::remove(marca);

    const char* casa = std::getenv("HOME");
    if (casa != nullptr && std::string(casa) != "/root") {
        conferir(como(lab, "root", {"test", "-e", casa}).codigo == 1, "home do host invisível");
    }
    conferir(como(lab, "root", {"sh", "-c", "test ! -e /run/podman/podman.sock && test ! -e /var/run/docker.sock"}).codigo == 0,
             "nenhum socket de contêiner do host");
}

void limites(LaboratorioPodman& lab) {
    const std::string pids = conteudo(lab, "/sys/fs/cgroup/pids.max");
    const std::string memoria = conteudo(lab, "/sys/fs/cgroup/memory.max");
    if (pids.empty() || memoria.empty()) {
        std::cout << "aviso: cgroup v2 não visível no laboratório; limites não conferidos\n";
        return;
    }
    conferir(pids == "128\n", "pids.max = 128");
    conferir(memoria == std::to_string(256 * 1024 * 1024) + "\n", "memory.max = 256 MiB");
}

void prazoEReinicio(LaboratorioPodman& lab) {
    const ResultadoProcesso lento = lab.executar({"penguin", {"sleep", "30"}, {}, 1s});
    conferir(lento.estourouPrazo, "prazo do comando respeitado");

    conferir(como(lab, "penguin", {"touch", "/home/penguin/marca"}).codigo == 0, "jogador cria arquivo");
    lab.reiniciar();
    conferir(como(lab, "penguin", {"test", "-e", "/home/penguin/marca"}).codigo == 1, "reiniciar descarta mudanças");
}

void remocao(LaboratorioPodman& lab) {
    lab.remover();
    conferir(!lab.existe(), "laboratório removido");
    conferir(th::teste::lanca<th::laboratorio::ErroLaboratorio>([&] { (void)como(lab, "penguin", {"id"}); }),
             "executar em laboratório removido lança");
    lab.remover();
}

void cenario(th::processo::ExecutorPosix& executor) {
    if (!th::laboratorio::imagemExiste(executor, imagem)) {
        std::cout << "construindo " << imagem << " (só na primeira vez)\n";
        th::laboratorio::construirImagem(executor, imagem, TH_CONTEXTO_IMAGEM);
    }
    LaboratorioPodman lab(executor, {nomeLab, imagem, {}});
    lab.remover();
    lab.criar();
    conferir(lab.existe(), "laboratório criado");
    try {
        identidade(lab);
        isolamento(lab);
        limites(lab);
        prazoEReinicio(lab);
    } catch (...) {
        lab.remover();
        throw;
    }
    remocao(lab);
}

} // namespace

int main() {
    th::processo::ExecutorPosix executor;
    if (!podmanDisponivel(executor)) {
        std::cout << "podman não encontrado: teste ignorado\n";
        return th::teste::ignorado;
    }
    try {
        cenario(executor);
    } catch (const std::exception& erro) {
        std::cerr << "erro: " << erro.what() << '\n';
        return EXIT_FAILURE;
    }
    return th::teste::encerrar("integracao_podman");
}
