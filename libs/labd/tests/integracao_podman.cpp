// Teste de integração com o Podman real (ADR 0006: semântica de Linux se testa em Linux real).
// Sai com 77 (ignorado pelo CTest) quando o Podman não está instalado.
#include "laboratorio/laboratorio_podman.hpp"
#include "processo/executor_posix.hpp"
#include "processo/pty_posix.hpp"
#include "terminal_teste.hpp"
#ifdef TH_COM_GHOSTTY
#include "sessao/sessao_terminal.hpp"
#include "vt/emulador_ghostty.hpp"
#endif
#include "verificacao.hpp"

#include <chrono>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <memory>
#include <string>
#include <thread>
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

// O jogo de verdade (M2): um shell persistente dentro do laboratório, com terminal.
void sessaoInterativa(LaboratorioPodman& lab) {
    using th::teste::contem;
    using th::teste::esperarTexto;
    auto canal = lab.abrirSessao("penguin", {100, 30});
    canal->escrever("echo INICIO=$(whoami)@$(hostname):$(pwd)\n");
    conferir(contem(esperarTexto(*canal, "INICIO=penguin@antarctica:/home/penguin", 30s),
                    "INICIO=penguin@antarctica:/home/penguin"),
             "sessão começa como penguin@antarctica na home");
    canal->escrever("mkdir -p estacao/radio && cd estacao/radio\n");
    canal->escrever("echo AQUI=$(pwd)\n");
    conferir(contem(esperarTexto(*canal, "AQUI=/home/penguin/estacao/radio"), "AQUI=/home/penguin/estacao/radio"),
             "cd persiste na sessão");
    canal->escrever("cd .. && echo sinal > radio.txt && cp radio.txt copia.txt && mv copia.txt nova.txt && "
                    "grep -c sinal nova.txt | sed 's/^/ACHOU=/'\n");
    conferir(contem(esperarTexto(*canal, "ACHOU=1"), "ACHOU=1"), "mkdir, cd .., cp, mv, grep e sed na sessão");
    canal->escrever("echo TERM=$TERM; stty size\n");
    const std::string tamanho = esperarTexto(*canal, "30 100");
    conferir(contem(tamanho, "TERM=xterm-256color"), "TERM definido na sessão");
    conferir(contem(tamanho, "30 100"), "tamanho do terminal chega ao laboratório");
    canal->redimensionar({120, 40});
    std::this_thread::sleep_for(300ms);
    canal->escrever("stty size\n");
    conferir(contem(esperarTexto(*canal, "40 120"), "40 120"), "redimensionar chega ao laboratório");
    canal->escrever("sh -c 'echo DORMINDO-$((3+4)); exec sleep 30'; echo NAO-DEVIA\n");
    (void)esperarTexto(*canal, "DORMINDO-7"); // o filho já roda em primeiro plano
    canal->escrever("\x03");
    (void)esperarTexto(*canal, "^C", 5s); // o terminal descarta a entrada pendente ao gerar SIGINT
    (void)canal->ler(300ms);
    canal->escrever("echo VIVO\n");
    const std::string interrompido = esperarTexto(*canal, "VIVO\r\n", 10s);
    conferir(contem(interrompido, "VIVO") && !contem(interrompido, "NAO-DEVIA"), "Ctrl+C interrompe no laboratório");
    canal->escrever("exit 4\n");
    conferir(th::teste::esperarFim(*canal, 15s) == 4, "exit encerra a sessão com o código do shell");
    conferir(como(lab, "penguin", {"test", "-f", "/home/penguin/estacao/radio.txt"}).codigo == 0,
             "o que a sessão fez fica no laboratório");
}

#ifdef TH_COM_GHOSTTY
// A tela que o jogador vai ver: sessão no laboratório passando pela libghostty-vt.
void telaDoJogo(LaboratorioPodman& lab) {
    const th::nucleo::TamanhoTerminal tamanho{80, 24};
    th::sessao::SessaoTerminal s(lab.abrirSessao("penguin", tamanho), std::make_unique<th::vt::EmuladorGhostty>(tamanho),
                                 tamanho);
    const auto esperar = [&](const std::string& alvo) {
        const auto limite = std::chrono::steady_clock::now() + 30s;
        while (std::chrono::steady_clock::now() < limite) {
            s.bombear(50ms);
            if (s.grade().texto().find(alvo) != std::string::npos) {
                return true;
            }
        }
        return false;
    };
    conferir(esperar("penguin@antarctica:~$"), "prompt do jogo desenhado na grade");
    s.teclar("mkdir -p porta && ls --color=always -d porta && echo FEITO-$((1+1))\n");
    conferir(esperar("FEITO-2"), "comando executado e desenhado");
    bool diretorioColorido = false;
    for (const auto& linha : s.grade().linhas) {
        if (!linha.empty() && linha.at(0).texto == "p" && !linha.at(0).frente.padrao) {
            diretorioColorido = true;
        }
    }
    conferir(diretorioColorido, "ls --color pinta o diretório na grade");
    s.teclar("exit\n");
    s.encerrar();
}
#endif

// Programas que o M2 precisa abrir (roadmap). Só na imagem oficial, que grava /etc/terminal-heroes-lab;
// uma imagem de desenvolvimento sem esse arquivo gera aviso em vez de falha.
void ferramentasDoJogo(LaboratorioPodman& lab) {
    if (como(lab, "root", {"test", "-f", "/etc/terminal-heroes-lab"}).codigo != 0) {
        std::cout << "aviso: imagem sem /etc/terminal-heroes-lab; ferramentas do jogo não conferidas\n";
        return;
    }
    for (const char* programa : {"bash", "less", "man", "nano", "vi", "htop", "tree", "file", "ps", "setfacl"}) {
        const std::string mensagem = std::string("programa disponível: ") + programa;
        conferir(como(lab, "penguin", {"sh", "-c", std::string("command -v ") + programa}).codigo == 0, mensagem.c_str());
    }
    for (const char* pagina : {"ls", "chmod", "grep", "sed", "bash"}) {
        const std::string mensagem = std::string("página de manual: ") + pagina;
        conferir(como(lab, "penguin", {"man", "-w", pagina}).codigo == 0, mensagem.c_str());
    }
}

void remocao(LaboratorioPodman& lab) {
    lab.remover();
    conferir(!lab.existe(), "laboratório removido");
    conferir(th::teste::lanca<th::laboratorio::ErroLaboratorio>([&] { (void)como(lab, "penguin", {"id"}); }),
             "executar em laboratório removido lança");
    lab.remover();
}

void cenario(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    if (!th::laboratorio::imagemExiste(executor, imagem)) {
        std::cout << "construindo " << imagem << " (só na primeira vez)\n";
        th::laboratorio::construirImagem(executor, imagem, TH_CONTEXTO_IMAGEM);
    }
    LaboratorioPodman lab(executor, terminais, {nomeLab, imagem, {}, "antarctica"});
    lab.remover();
    lab.criar();
    conferir(lab.existe(), "laboratório criado");
    try {
        identidade(lab);
        isolamento(lab);
        limites(lab);
        ferramentasDoJogo(lab);
        sessaoInterativa(lab);
#ifdef TH_COM_GHOSTTY
        telaDoJogo(lab);
#endif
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
        th::processo::AbridorPty terminais;
        cenario(executor, terminais);
    } catch (const std::exception& erro) {
        std::cerr << "erro: " << erro.what() << '\n';
        return EXIT_FAILURE;
    }
    return th::teste::encerrar("integracao_podman");
}
