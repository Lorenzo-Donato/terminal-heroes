#include "processo/posix_comum.hpp"

#include <csignal>
#include <mutex>
#include <sys/wait.h>
#include <unistd.h>

namespace th::processo::detalhe {

Descritor& Descritor::operator=(Descritor&& outro) noexcept {
    if (this != &outro) {
        fechar();
        fd_ = outro.soltar();
    }
    return *this;
}

int Descritor::soltar() noexcept {
    const int fd = fd_;
    fd_ = -1;
    return fd;
}

void Descritor::fechar() noexcept {
    if (fd_ >= 0) {
        ::close(fd_);
        fd_ = -1;
    }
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

int codigoDe(int status) noexcept {
    if (WIFEXITED(status)) {
        return WEXITSTATUS(status);
    }
    if (WIFSIGNALED(status)) {
        return 128 + WTERMSIG(status);
    }
    return -1;
}

void ignorarSigpipe() {
    static std::once_flag uma;
    std::call_once(uma, [] { ::signal(SIGPIPE, SIG_IGN); });
}

} // namespace th::processo::detalhe
