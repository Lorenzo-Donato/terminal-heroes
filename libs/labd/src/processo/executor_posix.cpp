#include "processo/executor_posix.hpp"

#include <array>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <fcntl.h>
#include <mutex>
#include <poll.h>
#include <stdexcept>
#include <sys/wait.h>
#include <unistd.h>

namespace th::processo {
namespace {

using Relogio = std::chrono::steady_clock;

class Descritor {
public:
    Descritor() = default;
    explicit Descritor(int fd) noexcept : fd_(fd) {}
    Descritor(const Descritor&) = delete;
    Descritor& operator=(const Descritor&) = delete;
    Descritor(Descritor&& outro) noexcept : fd_(outro.soltar()) {}
    Descritor& operator=(Descritor&& outro) noexcept {
        if (this != &outro) {
            fechar();
            fd_ = outro.soltar();
        }
        return *this;
    }
    ~Descritor() { fechar(); }

    [[nodiscard]] int get() const noexcept { return fd_; }
    [[nodiscard]] bool aberto() const noexcept { return fd_ >= 0; }
    int soltar() noexcept {
        const int fd = fd_;
        fd_ = -1;
        return fd;
    }
    void fechar() noexcept {
        if (fd_ >= 0) {
            ::close(fd_);
            fd_ = -1;
        }
    }

private:
    int fd_ = -1;
};

struct Cano {
    Descritor leitura;
    Descritor escrita;
};

Cano criarCano() {
    std::array<int, 2> fds{};
    if (::pipe2(fds.data(), O_CLOEXEC) != 0) {
        throw std::runtime_error("pipe2 falhou");
    }
    return {Descritor(fds[0]), Descritor(fds[1])};
}

std::vector<char*> argvDe(const std::vector<std::string>& argumentos) {
    std::vector<char*> argv;
    argv.reserve(argumentos.size() + 1);
    for (const std::string& argumento : argumentos) {
        argv.push_back(const_cast<char*>(argumento.c_str()));
    }
    argv.push_back(nullptr);
    return argv;
}

// Roda no filho entre fork e exec: só chamadas async-signal-safe.
[[noreturn]] void virarFilho(Cano& entrada, Cano& saida, Cano& erro, char* const* argv) {
    ::setpgid(0, 0);
    ::dup2(entrada.leitura.get(), STDIN_FILENO);
    ::dup2(saida.escrita.get(), STDOUT_FILENO);
    ::dup2(erro.escrita.get(), STDERR_FILENO);
    ::signal(SIGPIPE, SIG_DFL);
    ::execvp(argv[0], argv);
    ::_exit(127);
}

int codigoDe(int status) noexcept {
    if (WIFEXITED(status)) {
        return WEXITSTATUS(status);
    }
    if (WIFSIGNALED(status)) {
        return 128 + WTERMSIG(status);
    }
    return -1;
}

// Laço de E/S: envia a entrada, coleta stdout e stderr, respeita prazo e limite de saída.
class Conversa {
public:
    Conversa(const nucleo::PedidoProcesso& pedido, Descritor entrada, Descritor saida, Descritor erro)
        : pedido_(pedido), entrada_(std::move(entrada)), saida_(std::move(saida)), erro_(std::move(erro)),
          limite_(Relogio::now() + pedido.prazo) {
        if (pedido_.entrada.empty()) {
            entrada_.fechar();
        }
    }

    // Devolve false se o grupo precisa ser encerrado (prazo ou saída demais).
    bool conduzir(nucleo::ResultadoProcesso& resultado) {
        while (saida_.aberto() || erro_.aberto()) {
            const auto restante = std::chrono::duration_cast<std::chrono::milliseconds>(limite_ - Relogio::now());
            if (restante.count() <= 0) {
                resultado.estourouPrazo = true;
                return false;
            }
            if (!esperar(static_cast<int>(restante.count()), resultado)) {
                return false;
            }
        }
        return true;
    }

private:
    bool esperar(int milissegundos, nucleo::ResultadoProcesso& resultado) {
        std::array<pollfd, 3> fds{{{entrada_.get(), POLLOUT, 0}, {saida_.get(), POLLIN, 0}, {erro_.get(), POLLIN, 0}}};
        const int prontos = ::poll(fds.data(), fds.size(), milissegundos);
        if (prontos < 0 && errno != EINTR) {
            throw std::runtime_error("poll falhou");
        }
        if (fds[0].revents != 0) {
            escreverEntrada();
        }
        const bool coube = ler(saida_, fds[1].revents, resultado.saida, resultado) &&
                           ler(erro_, fds[2].revents, resultado.erro, resultado);
        return coube;
    }

    void escreverEntrada() {
        const std::string_view falta = std::string_view(pedido_.entrada).substr(enviados_);
        const ssize_t escritos = ::write(entrada_.get(), falta.data(), falta.size());
        if (escritos < 0 && errno != EINTR && errno != EAGAIN) {
            entrada_.fechar();
            return;
        }
        enviados_ += escritos > 0 ? static_cast<std::size_t>(escritos) : 0;
        if (enviados_ >= pedido_.entrada.size()) {
            entrada_.fechar();
        }
    }

    bool ler(Descritor& fd, short eventos, std::string& destino, nucleo::ResultadoProcesso& resultado) {
        if (!fd.aberto() || eventos == 0) {
            return true;
        }
        std::array<char, 4096> bloco{};
        const ssize_t lidos = ::read(fd.get(), bloco.data(), bloco.size());
        if (lidos <= 0) {
            if (lidos == 0 || (errno != EINTR && errno != EAGAIN)) {
                fd.fechar();
            }
            return true;
        }
        const std::size_t usado = resultado.saida.size() + resultado.erro.size();
        const std::size_t cabe = pedido_.limiteSaida > usado ? pedido_.limiteSaida - usado : 0;
        const auto novos = static_cast<std::size_t>(lidos);
        destino.append(bloco.data(), novos < cabe ? novos : cabe);
        if (novos > cabe) {
            resultado.saidaTruncada = true;
            return false;
        }
        return true;
    }

    const nucleo::PedidoProcesso& pedido_;
    Descritor entrada_;
    Descritor saida_;
    Descritor erro_;
    Relogio::time_point limite_;
    std::size_t enviados_ = 0;
};

int aguardar(pid_t pid) {
    int status = 0;
    while (::waitpid(pid, &status, 0) < 0) {
        if (errno != EINTR) {
            return -1;
        }
    }
    return codigoDe(status);
}

} // namespace

ExecutorPosix::ExecutorPosix() {
    static std::once_flag uma;
    std::call_once(uma, [] { ::signal(SIGPIPE, SIG_IGN); });
}

nucleo::ResultadoProcesso ExecutorPosix::executar(const nucleo::PedidoProcesso& pedido) {
    if (pedido.argumentos.empty() || pedido.argumentos.front().empty()) {
        throw std::invalid_argument("pedido de processo sem programa");
    }
    Cano entrada = criarCano();
    Cano saida = criarCano();
    Cano erro = criarCano();
    std::vector<char*> argv = argvDe(pedido.argumentos);

    const pid_t pid = ::fork();
    if (pid < 0) {
        throw std::runtime_error("fork falhou");
    }
    if (pid == 0) {
        virarFilho(entrada, saida, erro, argv.data());
    }
    ::setpgid(pid, pid); // evita a corrida com o setpgid do filho
    entrada.leitura.fechar();
    saida.escrita.fechar();
    erro.escrita.fechar();

    nucleo::ResultadoProcesso resultado;
    Conversa conversa(pedido, std::move(entrada.escrita), std::move(saida.leitura), std::move(erro.leitura));
    if (!conversa.conduzir(resultado)) {
        ::kill(-pid, SIGKILL);
    }
    resultado.codigo = aguardar(pid);
    return resultado;
}

} // namespace th::processo
