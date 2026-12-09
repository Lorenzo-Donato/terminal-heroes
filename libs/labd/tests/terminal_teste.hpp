#pragma once

// Ajuda dos testes de terminal: ler até aparecer um texto, com prazo.
#include "nucleo/terminal.hpp"

#include <chrono>
#include <string>
#include <string_view>

namespace th::teste {

// Lê do canal até `alvo` aparecer na saída acumulada ou o prazo acabar. Devolve tudo o que leu.
inline std::string esperarTexto(nucleo::CanalTerminal& canal, std::string_view alvo,
                                std::chrono::milliseconds prazo = std::chrono::seconds(10)) {
    std::string acumulado;
    const auto limite = std::chrono::steady_clock::now() + prazo;
    while (acumulado.find(alvo) == std::string::npos && std::chrono::steady_clock::now() < limite) {
        acumulado += canal.ler(std::chrono::milliseconds(50));
        if (!canal.ativo()) {
            acumulado += canal.ler(std::chrono::milliseconds(0));
            break;
        }
    }
    return acumulado;
}

inline bool contem(const std::string& texto, std::string_view trecho) {
    return texto.find(trecho) != std::string::npos;
}

// Espera o processo terminar e devolve o código de saída (ou -1 se não terminou no prazo).
inline int esperarFim(nucleo::CanalTerminal& canal, std::chrono::milliseconds prazo = std::chrono::seconds(10)) {
    const auto limite = std::chrono::steady_clock::now() + prazo;
    while (canal.ativo() && std::chrono::steady_clock::now() < limite) {
        (void)canal.ler(std::chrono::milliseconds(50));
    }
    return canal.codigoSaida().value_or(-1);
}

} // namespace th::teste
