#include "processo/ambiente.hpp"

#include <cctype>
#include <cstdlib>

namespace th::processo {
namespace {

// /mnt/c, /mnt/c/... : a montagem automática de um disco do Windows no WSL.
bool discoDoWindows(std::string_view pasta) {
    constexpr std::string_view raiz = "/mnt/";
    if (!pasta.starts_with(raiz) || pasta.size() < raiz.size() + 1) {
        return false;
    }
    const auto letra = static_cast<unsigned char>(pasta[raiz.size()]);
    return std::isalpha(letra) != 0 && (pasta.size() == raiz.size() + 1 || pasta[raiz.size() + 1] == '/');
}

} // namespace

std::string pathSemDiscosDoWindows(std::string_view path) {
    std::string limpo;
    while (true) {
        const std::size_t fim = path.find(':');
        const std::string_view pasta = path.substr(0, fim);
        if (!discoDoWindows(pasta)) {
            if (!limpo.empty()) {
                limpo += ':';
            }
            limpo += pasta;
        }
        if (fim == std::string_view::npos) {
            return limpo;
        }
        path.remove_prefix(fim + 1);
    }
}

void limparPathDoWindows() {
    const char* atual = std::getenv("PATH");
    if (atual == nullptr) {
        return;
    }
    const std::string limpo = pathSemDiscosDoWindows(atual);
    if (limpo != atual) {
        ::setenv("PATH", limpo.c_str(), 1);
    }
}

} // namespace th::processo
