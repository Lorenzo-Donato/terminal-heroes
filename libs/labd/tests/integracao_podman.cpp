// Teste de integração com o Podman real (ADR 0006: semântica de Linux se testa em Linux real).
// Sai com 77 (ignorado pelo CTest) quando o Podman não está instalado ou não é rootless (nesse caso
// confere antes que o labd se recusa a criar o laboratório). Com TH_EXIGIR_ROOTLESS=1 (o CI), um
// Podman que não é rootless é falha.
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

// Sessão com tela para os testes de programas de tela cheia.
class Tela {
public:
    explicit Tela(LaboratorioPodman& lab)
        : s_(lab.abrirSessao("penguin", {80, 24}), std::make_unique<th::vt::EmuladorGhostty>(th::nucleo::TamanhoTerminal{80, 24}),
             {80, 24}) {}
    ~Tela() { s_.encerrar(); }
    Tela(const Tela&) = delete;
    Tela& operator=(const Tela&) = delete;

    bool ver(const std::string& alvo, std::chrono::milliseconds prazo = 30s, bool relatar = true) {
        const auto limite = std::chrono::steady_clock::now() + prazo;
        while (std::chrono::steady_clock::now() < limite) {
            s_.bombear(50ms);
            if (s_.grade().texto().find(alvo) != std::string::npos) {
                return true;
            }
        }
        if (relatar) {
            std::cerr << "tela sem \"" << alvo << "\":\n" << s_.grade().texto();
        }
        return false;
    }
    void digitar(std::string_view bytes) { s_.teclar(bytes); }
    // Volta ao shell: confere com uma conta que só o shell faz.
    // Programas de tela cheia descartam a entrada pendente ao sair (TCSAFLUSH), então
    // o que for digitado antes do prompt voltar pode sumir: repete até o shell responder.
    bool noShell(int marca) {
        const auto alvo = "VOLTOU-" + std::to_string(marca);
        for (int tentativa = 1; tentativa <= 6; ++tentativa) {
            digitar("echo VOLTOU-$((" + std::to_string(marca) + "+0))\n");
            if (ver(alvo, 5s, tentativa == 6)) {
                return true;
            }
        }
        return false;
    }

private:
    th::sessao::SessaoTerminal s_;
};

// Os programas do roadmap do M2 abrem, desenham e fecham pela grade: less, man, nano, vi, htop,
// e o controle de tarefas (Ctrl+Z). Só na imagem oficial, que tem esses programas.
void programasDeTelaCheia(LaboratorioPodman& lab) {
    if (como(lab, "root", {"test", "-f", "/etc/terminal-heroes-lab"}).codigo != 0) {
        std::cout << "aviso: imagem sem /etc/terminal-heroes-lab; programas de tela cheia não conferidos\n";
        return;
    }
    Tela t(lab);
    conferir(t.ver("penguin@antarctica:~$"), "prompt antes dos programas");

    t.digitar("seq -f 'linha %g' 1 200 > muitas.txt; less muitas.txt\n");
    conferir(t.ver("linha 1") && t.ver("muitas.txt"), "less mostra o começo do arquivo");
    t.digitar("G");
    conferir(t.ver("linha 200"), "less vai ao fim com G");
    t.digitar("q");
    conferir(t.noShell(1), "less fecha com q");

    t.digitar("man ls\n");
    conferir(t.ver("LS(1)"), "man ls abre a página");
    t.digitar("q");
    conferir(t.noShell(2), "man fecha com q");

    t.digitar("nano nota.txt\n");
    conferir(t.ver("GNU nano"), "nano abre");
    t.digitar("pinguim");
    t.digitar("\x0f"); // Ctrl+O: gravar
    conferir(t.ver("Write to File"), "nano pergunta o nome");
    t.digitar("\r");
    conferir(t.ver("Wrote 1 line"), "nano confirma a gravação");
    t.digitar("\x18"); // Ctrl+X: sair
    conferir(t.noShell(3), "nano fecha com Ctrl+X");
    t.digitar("cat nota.txt\n");
    conferir(t.ver("pinguim"), "nano gravou o arquivo");

    t.digitar("vi diario.txt\n");
    // "~" sozinho também casa com o prompt; "[New" só aparece na linha de status do vim.
    conferir(t.ver("[New"), "vi abre o arquivo novo");
    t.digitar("iolá, mundo\x1b:wq\r");
    conferir(t.noShell(4), "vi grava e sai com :wq");
    t.digitar("cat diario.txt\n");
    conferir(t.ver("olá, mundo"), "vi gravou o arquivo com acento");

    t.digitar("htop\n");
    conferir(t.ver("Mem") || t.ver("Tasks"), "htop desenha os medidores");
    t.digitar("q");
    conferir(t.noShell(5), "htop fecha com q");

    t.digitar("sleep 300\n");
    std::this_thread::sleep_for(500ms);
    t.digitar("\x1a"); // Ctrl+Z
    conferir(t.ver("Stopped"), "Ctrl+Z suspende o processo");
    t.digitar("kill %1\n");
    conferir(t.noShell(6), "kill %1 e o shell segue");
    t.digitar("exit\n");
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

// Raiz só leitura e áreas graváveis com teto (cota de disco), sem perder o conteúdo da imagem.
void disco(LaboratorioPodman& lab) {
    conferir(como(lab, "root", {"touch", "/usr/bin/intruso"}).codigo != 0, "raiz só leitura, nem para o root");
    conferir(como(lab, "penguin", {"stat", "-c", "%U", "/home/penguin/.bashrc"}).saida == "penguin\n",
             "home da imagem copiada com o dono");
    conferir(como(lab, "penguin", {"sh", "-c", "echo ok > /home/penguin/nota && cat nota"}).saida == "ok\n", "home gravável");
    const ResultadoProcesso cheio = como(lab, "penguin", {"dd", "if=/dev/zero", "of=/tmp/grande", "bs=1M", "count=200"});
    conferir(cheio.codigo != 0 && cheio.erro.find("No space left") != std::string::npos, "cota de disco em /tmp");
    conferir(como(lab, "penguin", {"rm", "/tmp/grande"}).codigo == 0, "apaga o arquivo grande");
    conferir(como(lab, "penguin", {"sh", "-c", "df -m /home | tail -1"}).saida.find(" 128 ") != std::string::npos,
             "home com 128 MiB");
}

// Um contêiner com nome de laboratório, mas sem o rótulo do jogo, nunca é removido nem reusado.
void conteinerAlheio(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    const std::string nome = "th-alheio-" + std::to_string(::getpid());
    th::nucleo::PedidoProcesso pedido;
    pedido.argumentos = {"podman", "run", "--detach", "--network=none", "--name=" + nome, imagem, "sleep", "infinity"};
    pedido.prazo = 30s;
    conferir(executor.executar(pedido).sucesso(), "cria um contêiner sem o rótulo");
    LaboratorioPodman alheio(executor, terminais, {nome, imagem, {}});
    conferir(th::teste::lanca<th::laboratorio::ErroLaboratorio>([&] { alheio.remover(); }), "não remove contêiner alheio");
    conferir(th::teste::lanca<th::laboratorio::ErroLaboratorio>([&] { alheio.criar(); }), "não cria por cima");
    conferir(th::teste::lanca<th::laboratorio::ErroLaboratorio>([&] { (void)como(alheio, "penguin", {"id"}); }),
             "não executa em contêiner alheio");
    pedido.argumentos = {"podman", "container", "exists", nome};
    conferir(executor.executar(pedido).sucesso(), "o contêiner alheio continua lá");
    pedido.argumentos = {"podman", "rm", "--force", "--time=0", nome};
    (void)executor.executar(pedido);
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
        disco(lab);
        ferramentasDoJogo(lab);
        sessaoInterativa(lab);
#ifdef TH_COM_GHOSTTY
        telaDoJogo(lab);
        programasDeTelaCheia(lab);
#endif
        prazoEReinicio(lab);
    } catch (...) {
        lab.remover();
        throw;
    }
    remocao(lab);
    conteinerAlheio(executor, terminais);
}

// Sem Podman rootless, o labd tem de recusar criar o laboratório.
bool rootless(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    th::nucleo::PedidoProcesso pedido;
    pedido.argumentos = th::laboratorio::argumentosAmbiente();
    pedido.prazo = 30s;
    if (th::laboratorio::rootlessConfirmado(executor.executar(pedido).saida)) {
        return true;
    }
    LaboratorioPodman lab(executor, terminais, {nomeLab, imagem, {}});
    conferir(th::teste::lanca<th::laboratorio::ErroLaboratorio>([&] { lab.criar(); }),
             "sem Podman rootless o labd recusa criar o laboratório");
    return false;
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
        if (!rootless(executor, terminais)) {
            const char* exigir = std::getenv("TH_EXIGIR_ROOTLESS");
            if (exigir != nullptr && std::string(exigir) == "1") {
                std::cerr << "erro: o Podman não está rootless e TH_EXIGIR_ROOTLESS=1\n";
                return EXIT_FAILURE;
            }
            std::cout << "podman não é rootless: o labd recusou (conferido); resto ignorado\n";
            return th::teste::falhas == 0 ? th::teste::ignorado : EXIT_FAILURE;
        }
        cenario(executor, terminais);
    } catch (const std::exception& erro) {
        std::cerr << "erro: " << erro.what() << '\n';
        return EXIT_FAILURE;
    }
    return th::teste::encerrar("integracao_podman");
}
