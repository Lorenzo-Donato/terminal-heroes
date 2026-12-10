// Testes de abuso do laboratório (Ciclo A, Antarctic Shield): o jogador tenta esgotar ou escapar do
// laboratório e o laboratório aguenta, sem tocar no computador real. Toda carga aqui é finita (laços
// com teto, `timeout` e prazo do labd) e roda só dentro do contêiner descartável, nunca no host.
//
// Sai com 77 (ignorado pelo CTest) sem Podman rootless; com TH_EXIGIR_ROOTLESS=1 (o CI), isso é falha.
#include "podman_teste.hpp"
#include "laboratorio/laboratorio_podman.hpp"
#include "processo/executor_posix.hpp"
#include "processo/pty_posix.hpp"
#include "verificacao.hpp"

#include <chrono>
#include <cstdlib>
#include <iostream>
#include <string>
#include <thread>
#include <unistd.h>

namespace {

using namespace std::chrono_literals;
using th::laboratorio::LaboratorioPodman;
using th::nucleo::ResultadoProcesso;
using th::teste::conferir;

const std::string nomeLab = "th-seguranca-" + std::to_string(::getpid());

ResultadoProcesso como(LaboratorioPodman& lab, const std::string& usuario, const std::string& script,
                       std::chrono::milliseconds prazo = 30s) {
    return lab.executar({usuario, {"sh", "-c", script}, {}, prazo});
}

bool contem(const std::string& texto, const std::string& trecho) { return texto.find(trecho) != std::string::npos; }

// Número depois de "CHAVE=" na saída (-1 se não houver).
long valor(const std::string& saida, const std::string& chave) {
    const std::size_t pos = saida.find(chave + "=");
    if (pos == std::string::npos) {
        return -1;
    }
    try {
        return std::stol(saida.substr(pos + chave.size() + 1));
    } catch (const std::exception&) {
        return -1;
    }
}

// O laboratório volta a responder (em até 30 s: processos que sobraram de uma carga podem ainda estar
// saindo, e enquanto o teto de PIDs está cheio nem o podman exec consegue começar).
void continuaVivo(LaboratorioPodman& lab, const std::string& depois) {
    bool vivo = false;
    for (int tentativa = 0; tentativa < 15 && !vivo; ++tentativa) {
        vivo = como(lab, "penguin", "echo vivo", 10s).saida == "vivo\n";
        if (!vivo) {
            std::this_thread::sleep_for(2s);
        }
    }
    if (!vivo) {
        // Para achar a causa quando falhar no CI: o contêiner parou? Foi o OOM?
        std::cout << "estado do laboratório depois de " << depois << ": " << lab.estado() << '\n';
    }
    conferir(vivo, "o laboratório responde depois de " + depois);
}

// O jogador não tem capacidade nenhuma; o root do laboratório só tem as cinco que a preparação usa
// (CHOWN, DAC_OVERRIDE, FOWNER, SETUID, SETGID = 0xcb), e o seccomp filtra as chamadas de sistema.
// Mostra o que o laboratório enxerga do cgroup: sem o cgroup v2 visível, os testes de memória, PIDs e
// inodes só avisam, e o log diz por quê.
void cgroupVisivel(LaboratorioPodman& lab) {
    const ResultadoProcesso r = como(lab, "root", "cat /proc/self/cgroup; ls /sys/fs/cgroup | head -20; cat /sys/fs/cgroup/pids.max");
    std::cout << "cgroup do laboratório:\n" << r.saida << r.erro;
}

void capacidadesESeccomp(LaboratorioPodman& lab) {
    conferir(contem(como(lab, "penguin", "grep CapEff /proc/self/status").saida, "0000000000000000"),
             "penguin sem nenhuma capacidade");
    conferir(contem(como(lab, "root", "grep CapBnd /proc/self/status").saida, "00000000000000cb"),
             "root do laboratório só com CHOWN, DAC_OVERRIDE, FOWNER, SETUID e SETGID");
    conferir(contem(como(lab, "penguin", "grep Seccomp: /proc/self/status").saida, "2"), "seccomp em modo filtro");
    conferir(como(lab, "root", "mount -t tmpfs nada /tmp 2>/dev/null").codigo != 0, "nem o root monta sistemas de arquivos");
    conferir(como(lab, "root", "echo h > /proc/sysrq-trigger 2>/dev/null").codigo != 0, "sysrq do kernel inacessível");
    conferir(como(lab, "root", "test ! -e /dev/mem && test ! -e /dev/kmem && test ! -e /dev/sda").codigo == 0,
             "nenhum dispositivo do host");
    const long processos = valor(como(lab, "root", "echo N=$(ls /proc | grep -c '^[0-9]')").saida, "N");
    conferir(processos > 0 && processos < 20, "processos do host invisíveis (" + std::to_string(processos) + " no /proc)");
    conferir(como(lab, "root", "touch /etc/terminal-heroes-lab 2>/dev/null").codigo != 0,
             "arquivos da imagem protegidos até do root");
}

// Fork bomb com teto: 300 processos pedidos, no máximo 128 vivem. O dash encerra o shell quando um
// fork falha, então o bash comanda e o xargs é quem bate no teto. Depois de começar, a espera, a
// contagem e a limpeza usam só comandos internos do bash (read com prazo num FIFO, kill), que
// funcionam mesmo sem PIDs livres; os sleeps são curtos para não prenderem o laboratório.
void forkBombLimitada(LaboratorioPodman& lab) {
    const std::string script =
        "mkfifo /tmp/espera && exec 3<>/tmp/espera; "
        "seq 300 | xargs -P 300 -I{} sleep 8 2>/dev/null & "
        "read -t 3 -u 3; { read n < /sys/fs/cgroup/pids.current; } 2>/dev/null; echo PIDS=${n:--1}; kill -KILL 0";
    const ResultadoProcesso r = lab.executar({"penguin", {"bash", "-c", script}, {}, 60s});
    const long pids = valor(r.saida, "PIDS");
    if (pids < 0) {
        std::cout << "aviso: pids.current não visível (cgroup v1?); fork bomb conferida só pela sobrevivência\n";
    } else {
        conferir(pids <= 128, "fork bomb para em 128 processos (chegou a " + std::to_string(pids) + ")");
        conferir(pids >= 100, "a fork bomb chegou perto do teto (" + std::to_string(pids) + "): o teste exercitou o limite");
    }
    continuaVivo(lab, "uma fork bomb");
    (void)como(lab, "penguin", "rm -f /tmp/espera");
}

// Memória: um processo que guarda 400 MiB (uma "linha" sem fim) num laboratório de 256 MiB morre
// sozinho; o laboratório e o host seguem.
void memoriaLimitada(LaboratorioPodman& lab) {
    if (como(lab, "root", "test -r /sys/fs/cgroup/memory.max").codigo != 0) {
        std::cout << "aviso: cgroup v2 não visível; o Podman rootless ignora --memory aqui, memória não conferida\n";
        return;
    }
    const ResultadoProcesso r = como(lab, "penguin", "timeout 60 sh -c 'head -c 400M /dev/zero | tail -n 1 > /dev/null'", 90s);
    conferir(r.codigo != 0, "estourar a memória falha (código " + std::to_string(r.codigo) + ")");
    continuaVivo(lab, "estourar a memória");
}

// Inodes: o Podman 4.9 não aceita nr_inodes no tmpfs, então o teto vem do cgroup de memória. 50 mil
// arquivos vazios têm que aparecer no memory.current do laboratório (inode e dentry cobrados dele), o
// que mostra que milhões deles batem no --memory antes de pesar no host.
void inodesCobradosDaMemoria(LaboratorioPodman& lab) {
    const std::string script =
        "read antes < /sys/fs/cgroup/memory.current || exit 0; i=0; "
        "while [ $i -lt 50000 ] && : > /tmp/inode$i 2>/dev/null; do i=$((i+1)); done; "
        "read depois < /sys/fs/cgroup/memory.current; echo CRIADOS=$i KIB=$(( (depois - antes) / 1024 ))";
    const ResultadoProcesso r = como(lab, "penguin", script, 120s);
    const long criados = valor(r.saida, "CRIADOS");
    if (criados < 0) {
        std::cout << "aviso: memory.current não visível (cgroup v1?); inodes não conferidos\n";
        return;
    }
    const long kib = valor(r.saida, "KIB");
    conferir(criados == 50000, "cria 50 mil arquivos vazios (" + std::to_string(criados) + ")");
    conferir(kib > 10 * 1024, "os inodes contam na memória do laboratório (+" + std::to_string(kib) + " KiB)");
    conferir(como(lab, "penguin", "find /tmp -maxdepth 1 -name 'inode*' -delete", 60s).codigo == 0, "apaga os arquivos");
    continuaVivo(lab, "criar 50 mil arquivos");
}

// Descritores e core dump: tetos rígidos que o jogador não sobe.
void descritoresECore(LaboratorioPodman& lab) {
    conferir(como(lab, "penguin", "ulimit -n").saida == "1024\n", "1024 descritores abertos por processo");
    conferir(lab.executar({"penguin", {"bash", "-c", "ulimit -Hn 4096"}, {}, 10s}).codigo != 0,
             "o jogador não sobe o limite rígido de descritores");
    conferir(lab.executar({"penguin", {"bash", "-c", "ulimit -c"}, {}, 10s}).saida == "0\n", "sem core dump");
    const ResultadoProcesso r = lab.executar(
        {"penguin", {"bash", "-c", "n=0; while [ $n -lt 2000 ] && exec {fd}</dev/null; do n=$((n+1)); done 2>/dev/null; echo ABERTOS=$n"},
         {}, 30s});
    const long abertos = valor(r.saida, "ABERTOS");
    conferir(abertos > 900 && abertos < 1024, "abrir 2000 arquivos para no teto (" + std::to_string(abertos) + ")");
}

// Reiniciar recupera um laboratório que o jogador encheu de processos, sem depender do shell dele.
void recuperacao(LaboratorioPodman& lab) {
    (void)como(lab, "penguin", "for i in $(seq 1 200); do sleep 300 >/dev/null 2>&1 & done; exit 0", 30s);
    lab.reiniciar();
    const long processos = valor(como(lab, "root", "echo N=$(ls /proc | grep -c '^[0-9]')").saida, "N");
    conferir(processos > 0 && processos < 10, "reiniciar descarta os processos do jogador (" + std::to_string(processos) + ")");
    continuaVivo(lab, "reiniciar");
}

void cenario(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    th::teste::garantirImagem(executor);
    LaboratorioPodman lab(executor, terminais, {nomeLab, th::teste::imagemLab, {}, "antarctica"});
    lab.remover();
    lab.criar();
    try {
        cgroupVisivel(lab);
        capacidadesESeccomp(lab);
        descritoresECore(lab);
        forkBombLimitada(lab);
        memoriaLimitada(lab);
        inodesCobradosDaMemoria(lab);
        recuperacao(lab);
    } catch (...) {
        lab.remover();
        throw;
    }
    lab.remover();
}

} // namespace

int main() {
    th::processo::ExecutorPosix executor;
    try {
        if (!th::teste::podmanRootless(executor)) {
            const char* exigir = std::getenv("TH_EXIGIR_ROOTLESS");
            if (exigir != nullptr && std::string(exigir) == "1") {
                std::cerr << "erro: sem Podman rootless e TH_EXIGIR_ROOTLESS=1\n";
                return EXIT_FAILURE;
            }
            std::cout << "sem Podman rootless: teste ignorado\n";
            return th::teste::ignorado;
        }
        th::processo::AbridorPty terminais;
        cenario(executor, terminais);
    } catch (const std::exception& erro) {
        std::cerr << "erro: " << erro.what() << '\n';
        return EXIT_FAILURE;
    }
    return th::teste::encerrar("integracao_seguranca");
}
