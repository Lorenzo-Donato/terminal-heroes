#pragma once

#include "nucleo/emulador.hpp"

#include <cstdint>
#include <string>
#include <vector>

// Texto do histórico do terminal (scrollback) para copiar além da tela. Funções puras sobre as
// células que o emulador já guarda: nada de reinterpretar ANSI nem de manter outra cópia da saída.
// A busca não mora aqui: é da libghostty-vt (EmuladorTerminal::buscar).
namespace th::sessao {

// Uma linha como texto UTF-8, com a coluna de cada byte (um caractere largo ocupa duas colunas e
// as continuações não entram no texto).
struct LinhaDeTexto {
    std::string texto;
    std::vector<std::uint16_t> coluna; // coluna[i] = coluna do byte i de texto
};

[[nodiscard]] LinhaDeTexto linhaDeTexto(const std::vector<nucleo::Celula>& celulas);


} // namespace th::sessao
