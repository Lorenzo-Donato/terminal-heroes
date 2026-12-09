#pragma once

// Mini-framework de verificação dos testes do labd: sem dependências externas.
#include <cstdlib>
#include <iostream>
#include <stdexcept>
#include <string>

namespace th::teste {

inline int falhas = 0;

inline void conferir(bool certo, const std::string& mensagem) {
    if (!certo) {
        std::cerr << "FALHOU: " << mensagem << '\n';
        ++falhas;
    }
}

template <typename Excecao = std::invalid_argument, typename Funcao>
bool lanca(Funcao funcao) {
    try {
        funcao();
    } catch (const Excecao&) {
        return true;
    }
    return false;
}

inline int encerrar(const char* suite) {
    if (falhas > 0) {
        std::cerr << suite << ": " << falhas << " verificação(ões) falharam\n";
        return EXIT_FAILURE;
    }
    std::cout << suite << ": todas as verificações passaram\n";
    return EXIT_SUCCESS;
}

// Código que o CTest entende como "teste ignorado" (SKIP_RETURN_CODE).
inline constexpr int ignorado = 77;

} // namespace th::teste
