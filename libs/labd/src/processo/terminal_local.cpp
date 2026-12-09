#include "processo/terminal_local.hpp"

#include <array>
#include <atomic>
#include <cerrno>
#include <csignal>
#include <poll.h>
#include <string_view>
#include <sys/ioctl.h>
#include <termios.h>
#include <unistd.h>

namespace th::processo {
namespace {

using namespace std::chrono_literals;

std::atomic<bool> janelaMudou{false};

extern "C" void aoMudarJanela(int) {
    janelaMudou.store(true);
}

// Modo bruto enquanto existir; restaura o terminal ao sair, inclusive por exceção.
class ModoBruto {
public:
    ModoBruto() {
        if (::isatty(STDIN_FILENO) == 1 && ::tcgetattr(STDIN_FILENO, &original_) == 0) {
            termios bruto = original_;
            ::cfmakeraw(&bruto);
            ativo_ = ::tcsetattr(STDIN_FILENO, TCSANOW, &bruto) == 0;
        }
    }
    ~ModoBruto() {
        if (ativo_) {
            ::tcsetattr(STDIN_FILENO, TCSANOW, &original_);
        }
    }
    ModoBruto(const ModoBruto&) = delete;
    ModoBruto& operator=(const ModoBruto&) = delete;

private:
    termios original_{};
    bool ativo_ = false;
};

void escreverTudo(int fd, std::string_view bytes) {
    while (!bytes.empty()) {
        const ssize_t n = ::write(fd, bytes.data(), bytes.size());
        if (n > 0) {
            bytes.remove_prefix(static_cast<std::size_t>(n));
        } else if (n < 0 && errno != EINTR) {
            return;
        }
    }
}

// Lê o que houver no stdin e repassa. Devolve false quando o stdin acabou.
bool repassarEntrada(nucleo::CanalTerminal& canal) {
    pollfd fd{STDIN_FILENO, POLLIN, 0};
    if (::poll(&fd, 1, 10) <= 0) {
        return true;
    }
    std::array<char, 4096> bloco{};
    const ssize_t n = ::read(STDIN_FILENO, bloco.data(), bloco.size());
    if (n > 0) {
        canal.escrever(std::string_view(bloco.data(), static_cast<std::size_t>(n)));
        return true;
    }
    return n < 0 && errno == EINTR;
}

} // namespace

std::optional<nucleo::TamanhoTerminal> tamanhoTerminalLocal() {
    winsize janela{};
    if (::ioctl(STDOUT_FILENO, TIOCGWINSZ, &janela) != 0 || janela.ws_col == 0 || janela.ws_row == 0) {
        return std::nullopt;
    }
    const nucleo::TamanhoTerminal tamanho{janela.ws_col, janela.ws_row};
    return nucleo::tamanhoValido(tamanho) ? std::optional(tamanho) : std::nullopt;
}

int conectarTerminalLocal(nucleo::CanalTerminal& canal) {
    struct sigaction acao{};
    acao.sa_handler = aoMudarJanela;
    ::sigaction(SIGWINCH, &acao, nullptr);
    const ModoBruto modo;
    bool entradaAberta = true;
    while (canal.ativo()) {
        if (janelaMudou.exchange(false)) {
            if (const auto tamanho = tamanhoTerminalLocal()) {
                canal.redimensionar(*tamanho);
            }
        }
        if (entradaAberta && !repassarEntrada(canal)) {
            entradaAberta = false;
            canal.escrever("\x04");
        }
        escreverTudo(STDOUT_FILENO, canal.ler(entradaAberta ? 10ms : 50ms));
    }
    escreverTudo(STDOUT_FILENO, canal.ler(0ms));
    return canal.encerrar();
}

} // namespace th::processo
