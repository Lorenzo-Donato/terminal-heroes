#include "nucleo/identificadores.hpp"

#include <algorithm>

namespace th::nucleo {
namespace {

bool minusculaOuDigito(char c) noexcept {
    return (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9');
}

template <typename Permitido>
bool todosPermitidos(std::string_view texto, Permitido permitido) noexcept {
    return std::all_of(texto.begin(), texto.end(), permitido);
}

} // namespace

bool campanhaValida(std::string_view campanha) noexcept {
    return campanha.size() == 32 && campanha.find_first_not_of("0123456789abcdef") == std::string_view::npos;
}

bool nomeLaboratorioValido(std::string_view nome) noexcept {
    if (nome.starts_with("th-c-") && nome.size() > 38 && nome[37] == '-' && campanhaValida(nome.substr(5, 32))) {
        nome.remove_prefix(38);
        return !nome.empty() && nome.size() <= 40 && nome.front() != '-' &&
               todosPermitidos(nome, [](char c) { return minusculaOuDigito(c) || c == '-'; });
    }
    constexpr std::string_view prefixo = "th-";
    if (!nome.starts_with(prefixo)) {
        return false;
    }
    const std::string_view resto = nome.substr(prefixo.size());
    if (resto.empty() || resto.size() > 40 || resto.front() == '-') {
        return false;
    }
    return todosPermitidos(resto, [](char c) { return minusculaOuDigito(c) || c == '-'; });
}

bool usuarioValido(std::string_view usuario) noexcept {
    if (usuario.empty() || usuario.size() > 32) {
        return false;
    }
    const char primeiro = usuario.front();
    if (!((primeiro >= 'a' && primeiro <= 'z') || primeiro == '_')) {
        return false;
    }
    return todosPermitidos(usuario, [](char c) { return minusculaOuDigito(c) || c == '_' || c == '-'; });
}

bool hostValido(std::string_view host) noexcept {
    if (host.empty() || host.size() > 63 || host.front() == '-' || host.back() == '-') {
        return false;
    }
    return todosPermitidos(host, [](char c) { return minusculaOuDigito(c) || c == '-'; });
}

bool imagemValida(std::string_view imagem) noexcept {
    if (imagem.empty() || imagem.size() > 200 || imagem.front() == '-' || imagem.front() == '/') {
        return false;
    }
    return todosPermitidos(imagem, [](char c) {
        return minusculaOuDigito(c) || c == '.' || c == '/' || c == ':' || c == '_' || c == '@' || c == '-';
    });
}

} // namespace th::nucleo
