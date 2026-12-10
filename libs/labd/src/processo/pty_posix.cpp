#include "processo/pty_posix.hpp"

#include <algorithm>
#include "processo/posix_comum.hpp"

#include <array>
#include <cerrno>
#include <csignal>
#include <cstdlib>
#include <fcntl.h>
#include <poll.h>
#include <stdexcept>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <termios.h>
#include <thread>
#include <unistd.h>

namespace th::processo {
namespace {

using namespace std::chrono_literals;
using detalhe::Descritor;

constexpr std::size_t blocoLeitura = 64 * 1024;
constexpr auto esperaPorHangup = 500ms;

winsize janelaDe(nucleo::TamanhoTerminal tamanho) noexcept {
    winsize janela{};
    janela.ws_col = tamanho.colunas;
    janela.ws_row = tamanho.linhas;
    return janela;
}

Descritor abrirMestre(nucleo::TamanhoTerminal tamanho) {
    Descritor mestre(::posix_openpt(O_RDWR | O_NOCTTY));
    if (!mestre.aberto() || ::grantpt(mestre.get()) != 0 || ::unlockpt(mestre.get()) != 0) {
        throw std::runtime_error("não foi possível criar o pseudoterminal");
    }
    ::fcntl(mestre.get(), F_SETFD, FD_CLOEXEC);
    const winsize janela = janelaDe(tamanho);
    ::ioctl(mestre.get(), TIOCSWINSZ, &janela);
    return mestre;
}

// Roda no filho entre fork e exec: só chamadas async-signal-safe.
[[noreturn]] void virarFilho(const char* escravo, char* const* argv) {
    ::setsid();
    const int fd = ::open(escravo, O_RDWR);
    if (fd < 0) {
        ::_exit(127);
    }
    ::ioctl(fd, TIOCSCTTY, 0);
    ::dup2(fd, STDIN_FILENO);
    ::dup2(fd, STDOUT_FILENO);
    ::dup2(fd, STDERR_FILENO);
    if (fd > STDERR_FILENO) {
        ::close(fd);
    }
    ::signal(SIGPIPE, SIG_DFL);
    ::execvp(argv[0], argv);
    ::_exit(127);
}

class CanalPty final : public nucleo::CanalTerminal {
public:
    CanalPty(Descritor mestre, pid_t pid) : mestre_(std::move(mestre)), pid_(pid) {
        ::fcntl(mestre_.get(), F_SETFL, ::fcntl(mestre_.get(), F_GETFL) | O_NONBLOCK);
    }
    ~CanalPty() override { encerrar(); }

    // Nunca bloqueia: o que o processo ainda não leu espera numa fila de até maximoPendente bytes,
    // esvaziada aqui e a cada ler(). Um programa que não lê o terminal (sleep, um laço) não trava o
    // labd inteiro; o excesso de uma colagem enorme é descartado, como num terminal cheio.
    void escrever(std::string_view bytes) override {
        if (!mestre_.aberto()) {
            return;
        }
        const std::size_t cabe = maximoPendente - std::min(maximoPendente, pendente_.size());
        pendente_.append(bytes.substr(0, cabe));
        descarregar();
    }

    std::string ler(std::chrono::milliseconds espera) override {
        descarregar();
        std::string recebido;
        if (!mestre_.aberto() || terminou_ || !esperar(POLLIN, espera)) {
            return recebido;
        }
        std::array<char, blocoLeitura> bloco{};
        for (;;) {
            const ssize_t n = ::read(mestre_.get(), bloco.data(), bloco.size());
            if (n > 0) {
                recebido.append(bloco.data(), static_cast<std::size_t>(n));
            } else if (n < 0 && errno == EINTR) {
                continue;
            } else {
                if (n == 0 || errno != EAGAIN) {
                    terminou_ = true; // EIO: o último descritor do lado escravo fechou
                }
                return recebido;
            }
        }
    }

    void redimensionar(nucleo::TamanhoTerminal tamanho) override {
        if (!nucleo::tamanhoValido(tamanho)) {
            throw std::invalid_argument("tamanho de terminal inválido");
        }
        const winsize janela = janelaDe(tamanho);
        if (mestre_.aberto()) {
            ::ioctl(mestre_.get(), TIOCSWINSZ, &janela);
        }
    }

    bool ativo() override { return !codigoSaida().has_value(); }

    std::optional<int> codigoSaida() override {
        colher(WNOHANG);
        return codigo_;
    }

    int encerrar() override {
        if (!codigoSaida()) {
            ::kill(-pid_, SIGHUP);
            for (auto prazo = std::chrono::steady_clock::now() + esperaPorHangup;
                 !colher(WNOHANG) && std::chrono::steady_clock::now() < prazo;) {
                std::this_thread::sleep_for(10ms);
            }
            if (!codigo_) {
                ::kill(-pid_, SIGKILL);
                colher(0);
            }
        }
        mestre_.fechar();
        return codigo_.value_or(-1);
    }

private:
    static constexpr std::size_t maximoPendente = 64 * 1024;

    void descarregar() {
        while (!pendente_.empty() && mestre_.aberto()) {
            const ssize_t n = ::write(mestre_.get(), pendente_.data(), pendente_.size());
            if (n > 0) {
                pendente_.erase(0, static_cast<std::size_t>(n));
            } else if (n < 0 && errno == EINTR) {
                continue;
            } else if (n < 0 && errno == EAGAIN) {
                return; // o processo ainda não leu: fica para depois
            } else {
                pendente_.clear(); // o processo fechou o terminal: os bytes não têm destino
                return;
            }
        }
    }

    bool esperar(short evento, std::chrono::milliseconds espera) {
        pollfd fd{mestre_.get(), evento, 0};
        const int pronto = ::poll(&fd, 1, static_cast<int>(espera.count()));
        return pronto > 0 && (fd.revents & (evento | POLLHUP | POLLERR)) != 0;
    }

    // Recolhe o filho se ele terminou. Devolve true quando o código de saída é conhecido.
    bool colher(int opcoes) {
        if (codigo_) {
            return true;
        }
        int status = 0;
        pid_t r = 0;
        do {
            r = ::waitpid(pid_, &status, opcoes);
        } while (r < 0 && errno == EINTR);
        if (r == pid_) {
            codigo_ = detalhe::codigoDe(status);
        }
        return codigo_.has_value();
    }

    Descritor mestre_;
    std::string pendente_; // bytes que o processo ainda não leu (até maximoPendente)
    pid_t pid_;
    std::optional<int> codigo_;
    bool terminou_ = false;
};

} // namespace

AbridorPty::AbridorPty() {
    detalhe::ignorarSigpipe();
}

std::unique_ptr<nucleo::CanalTerminal> AbridorPty::abrir(const nucleo::PedidoTerminal& pedido) {
    if (pedido.argumentos.empty() || pedido.argumentos.front().empty()) {
        throw std::invalid_argument("pedido de terminal sem programa");
    }
    if (!nucleo::tamanhoValido(pedido.tamanho)) {
        throw std::invalid_argument("tamanho de terminal inválido");
    }
    Descritor mestre = abrirMestre(pedido.tamanho);
    const char* nomeEscravo = ::ptsname(mestre.get());
    if (nomeEscravo == nullptr) {
        throw std::runtime_error("ptsname falhou");
    }
    const std::string escravo(nomeEscravo); // copia antes do fork: ptsname usa memória estática
    std::vector<char*> argv = detalhe::argvDe(pedido.argumentos);
    const pid_t pid = ::fork();
    if (pid < 0) {
        throw std::runtime_error("fork falhou");
    }
    if (pid == 0) {
        virarFilho(escravo.c_str(), argv.data());
    }
    return std::make_unique<CanalPty>(std::move(mestre), pid);
}

} // namespace th::processo
