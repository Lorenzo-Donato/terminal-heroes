#include "processo/linhas_stdio.hpp"

#include <array>
#include <cerrno>
#include <poll.h>
#include <unistd.h>

namespace th::processo {

LeitorDeLinhas::LeitorDeLinhas(int descritor, std::size_t maximo) : descritor_(descritor), maximo_(maximo) {}

std::optional<std::vector<std::string>> LeitorDeLinhas::ler(std::chrono::milliseconds espera) {
    std::vector<std::string> linhas;
    pollfd fd{descritor_, POLLIN, 0};
    if (::poll(&fd, 1, static_cast<int>(espera.count())) <= 0) {
        return linhas;
    }
    std::array<char, 16 * 1024> bloco{};
    const ssize_t n = ::read(descritor_, bloco.data(), bloco.size());
    if (n == 0 || (n < 0 && errno != EINTR && errno != EAGAIN)) {
        return std::nullopt;
    }
    for (ssize_t i = 0; i < n; ++i) {
        const char c = bloco[static_cast<std::size_t>(i)];
        if (c == '\n') {
            linhas.push_back(descartando_ ? std::string() : std::move(pendente_));
            pendente_.clear();
            descartando_ = false;
        } else if (!descartando_) {
            pendente_ += c;
            if (pendente_.size() > maximo_) {
                pendente_.clear();
                descartando_ = true;
            }
        }
    }
    return linhas;
}

void escreverLinha(int descritor, std::string_view linha) {
    std::string tudo(linha);
    tudo += '\n';
    std::string_view resto = tudo;
    while (!resto.empty()) {
        const ssize_t n = ::write(descritor, resto.data(), resto.size());
        if (n > 0) {
            resto.remove_prefix(static_cast<std::size_t>(n));
        } else if (n < 0 && errno != EINTR && errno != EAGAIN) {
            return;
        }
    }
}

} // namespace th::processo
