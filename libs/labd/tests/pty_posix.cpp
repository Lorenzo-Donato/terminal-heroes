// Testes do adaptador de pseudoterminal com processos reais: o shell precisa acreditar que está
// num terminal (isatty, tamanho, Ctrl+C), como estará dentro do laboratório.
#include "processo/pty_posix.hpp"
#include "terminal_teste.hpp"
#include "verificacao.hpp"

#include <chrono>
#include <memory>

namespace {

using namespace std::chrono_literals;
using th::nucleo::TamanhoTerminal;
using th::teste::conferir;
using th::teste::contem;
using th::teste::esperarTexto;

std::unique_ptr<th::nucleo::CanalTerminal> shell(th::processo::AbridorPty& abridor, TamanhoTerminal t = {80, 24}) {
    // PS1 fixo e sem rc do usuário: a saída fica previsível em qualquer máquina.
    return abridor.abrir({{"env", "-i", "PS1=$ ", "TERM=dumb", "sh"}, t});
}

void ehUmTerminal(th::processo::AbridorPty& abridor) {
    auto canal = shell(abridor, {100, 30});
    canal->escrever("test -t 0 && test -t 1 && echo TERMINAL-$((6*7))\n");
    conferir(contem(esperarTexto(*canal, "TERMINAL-42"), "TERMINAL-42"), "stdin e stdout são um terminal");
    canal->escrever("stty size\n");
    conferir(contem(esperarTexto(*canal, "30 100"), "30 100"), "tamanho inicial chega ao processo");
    canal->redimensionar({120, 40});
    canal->escrever("stty size\n");
    conferir(contem(esperarTexto(*canal, "40 120"), "40 120"), "redimensionar muda o tamanho visto pelo processo");
    conferir(th::teste::lanca([&] { canal->redimensionar({1, 1}); }), "tamanho inválido rejeitado");
}

void estadoPersiste(th::processo::AbridorPty& abridor) {
    auto canal = shell(abridor);
    canal->escrever("cd /tmp\n");
    canal->escrever("echo AQUI=$(pwd)\n");
    conferir(contem(esperarTexto(*canal, "AQUI=/tmp"), "AQUI=/tmp"), "cd persiste entre comandos");
    canal->escrever("exit 3\n");
    conferir(th::teste::esperarFim(*canal) == 3, "código de saída do shell");
    conferir(!canal->ativo(), "canal inativo depois do exit");
    canal->escrever("ignorado\n"); // não pode travar nem lançar
    conferir(canal->encerrar() == 3, "encerrar é idempotente e devolve o código");
}

void ctrlCInterrompe(th::processo::AbridorPty& abridor) {
    auto canal = shell(abridor);
    // Só interrompe depois que o shell está lendo: antes disso o ^C mataria o próprio processo.
    canal->escrever("echo PRONTO-$((2+3))\n");
    (void)esperarTexto(*canal, "PRONTO-5");
    // O filho anuncia que já está rodando (e já é o grupo em primeiro plano) antes do ^C.
    canal->escrever("sh -c 'echo DORMINDO-$((3+4)); exec sleep 30'; echo NAO-DEVIA\n");
    (void)esperarTexto(*canal, "DORMINDO-7");
    const auto inicio = std::chrono::steady_clock::now();
    canal->escrever("\x03");
    // O terminal descarta a entrada pendente quando gera SIGINT: espera o eco do ^C e o shell voltar.
    (void)esperarTexto(*canal, "^C", 3s);
    (void)canal->ler(300ms);
    canal->escrever("echo VIVO-$((1+1))\n");
    const std::string saida = esperarTexto(*canal, "VIVO-2", 5s);
    conferir(contem(saida, "VIVO-2"), "Ctrl+C interrompe o comando e o shell continua");
    conferir(!contem(saida, "NAO-DEVIA"), "Ctrl+C cancela a linha inteira");
    conferir(std::chrono::steady_clock::now() - inicio < 5s, "interrupção imediata");
}

void encerrarMataOGrupo(th::processo::AbridorPty& abridor) {
    auto canal = abridor.abrir({{"sh", "-c", "sleep 100 & sleep 100"}, {80, 24}});
    (void)canal->ler(200ms);
    const auto inicio = std::chrono::steady_clock::now();
    const int codigo = canal->encerrar();
    conferir(std::chrono::steady_clock::now() - inicio < 3s, "encerrar não espera o processo terminar sozinho");
    conferir(codigo == 128 + 1 || codigo == 128 + 9, "processo morto por SIGHUP ou SIGKILL");
}

void programaInexistente(th::processo::AbridorPty& abridor) {
    auto canal = abridor.abrir({{"programa-que-nao-existe-th"}, {80, 24}});
    conferir(th::teste::esperarFim(*canal) == 127, "programa inexistente termina com 127");
    conferir(th::teste::lanca([&] { (void)abridor.abrir({{}, {80, 24}}); }), "argv vazio rejeitado");
    conferir(th::teste::lanca([&] { (void)abridor.abrir({{"sh"}, {0, 0}}); }), "tamanho zero rejeitado");
}

void muitaSaida(th::processo::AbridorPty& abridor) {
    auto canal = abridor.abrir({{"sh", "-c", "seq 1 20000; echo FIM"}, {80, 24}});
    const std::string saida = esperarTexto(*canal, "FIM", 20s);
    conferir(contem(saida, "19999") && contem(saida, "FIM"), "saída grande chega inteira");
}

// Um programa que não lê o terminal não trava quem escreve: os bytes esperam numa fila limitada e
// chegam quando ele volta a ler; o excesso de uma colagem enorme é descartado.
void escreverNaoBloqueia(th::processo::AbridorPty& abridor) {
    auto canal = abridor.abrir({{"sh", "-c", "sleep 2; read x; echo LIDO=$x; sleep 30"}, {80, 24}});
    const auto inicio = std::chrono::steady_clock::now();
    canal->escrever("abc\n");
    canal->escrever(std::string(300 * 1024, 'z'));
    conferir(std::chrono::steady_clock::now() - inicio < 1s, "escrever 300 KiB num processo que não lê volta na hora");
    conferir(contem(esperarTexto(*canal, "LIDO=abc", 15s), "LIDO=abc"), "o que estava na fila chega quando ele lê");
    canal->encerrar();
}

} // namespace

int main() {
    th::processo::AbridorPty abridor;
    ehUmTerminal(abridor);
    estadoPersiste(abridor);
    ctrlCInterrompe(abridor);
    encerrarMataOGrupo(abridor);
    programaInexistente(abridor);
    muitaSaida(abridor);
    escreverNaoBloqueia(abridor);
    return th::teste::encerrar("pty_posix");
}
