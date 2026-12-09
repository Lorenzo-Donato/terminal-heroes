// Integração PTY + libghostty-vt com processos reais: o que um shell escreve vira grade de células.
#include "processo/pty_posix.hpp"
#include "sessao/sessao_terminal.hpp"
#include "verificacao.hpp"
#include "vt/emulador_ghostty.hpp"

#include <chrono>
#include <memory>

namespace {

using namespace std::chrono_literals;
using th::teste::conferir;

// Bombeia até `alvo` aparecer na tela ou o prazo acabar.
bool esperarNaTela(th::sessao::SessaoTerminal& s, const std::string& alvo, std::chrono::milliseconds prazo = 10s) {
    const auto limite = std::chrono::steady_clock::now() + prazo;
    while (std::chrono::steady_clock::now() < limite) {
        s.bombear(50ms);
        if (s.grade().texto().find(alvo) != std::string::npos) {
            return true;
        }
    }
    return false;
}

} // namespace

int main() {
    th::processo::AbridorPty abridor;
    const th::nucleo::TamanhoTerminal tamanho{60, 10};
    th::sessao::SessaoTerminal s(abridor.abrir({{"env", "-i", "PS1=$ ", "TERM=xterm-256color", "sh"}, tamanho}),
                                 std::make_unique<th::vt::EmuladorGhostty>(tamanho), tamanho);
    s.teclar("printf '\\033[1;31mPERIGO\\033[0m %s\\n' $((6*7))\n");
    conferir(esperarNaTela(s, "PERIGO 42"), "saída do shell aparece na grade");
    const auto g = s.grade();
    bool achouNegritoVermelho = false;
    for (const auto& linha : g.linhas) {
        if (!linha.empty() && linha.at(0).texto == "P" && (linha.at(0).estilo & th::nucleo::negrito) != 0) {
            achouNegritoVermelho = !linha.at(0).frente.padrao && linha.at(0).frente.r > linha.at(0).frente.g;
        }
    }
    conferir(achouNegritoVermelho, "cor e negrito chegam à célula");
    s.redimensionar({80, 12});
    s.teclar("stty size\n");
    conferir(esperarNaTela(s, "12 80"), "redimensionar chega ao processo e à tela");
    conferir(s.grade().linhas.size() == 12, "grade com o novo tamanho");
    s.teclar("clear\n");
    conferir(esperarNaTela(s, "$"), "prompt volta depois do clear");
    s.teclar("exit\n");
    s.encerrar();
    return th::teste::encerrar("sessao_ghostty");
}
