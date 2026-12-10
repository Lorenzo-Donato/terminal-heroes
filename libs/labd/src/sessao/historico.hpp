#pragma once

#include "nucleo/emulador.hpp"

#include <cstdint>
#include <string>
#include <string_view>
#include <vector>

// Texto do histórico do terminal (scrollback) para busca e cópia além da tela. Funções puras sobre
// as células que o emulador já guarda: nada de reinterpretar ANSI nem de manter outra cópia da saída.
namespace th::sessao {

// Uma linha como texto UTF-8, com a coluna de cada byte (um caractere largo ocupa duas colunas e
// as continuações não entram no texto).
struct LinhaDeTexto {
    std::string texto;
    std::vector<std::uint16_t> coluna; // coluna[i] = coluna do byte i de texto
};

struct Ocorrencia {
    std::int64_t linha = -1;      // linha no histórico (0 = topo); -1 = nenhuma
    std::uint16_t coluna = 0;     // primeira coluna
    std::uint16_t comprimento = 0; // em colunas
    std::size_t indice = 0;       // posição desta ocorrência, de 1 a total, em ordem de leitura
    std::size_t total = 0;        // ocorrências no histórico inteiro
};

// Ponto do histórico de onde a busca segue: a ocorrência seguinte começa depois dele (antes dele
// com paraCima). coluna < 0: a linha inteira conta como o ponto (pula a linha toda).
struct PontoDeBusca {
    std::int64_t linha = -1;
    std::int32_t coluna = -1;
};

[[nodiscard]] LinhaDeTexto linhaDeTexto(const std::vector<nucleo::Celula>& celulas);

// Próxima ocorrência de `termo` (maiúsculas e minúsculas ASCII iguais) depois do ponto `de`, ou
// antes dele com `paraCima`; dá a volta no histórico quando chega ao fim. Termo vazio: nenhuma.
[[nodiscard]] Ocorrencia procurar(const std::vector<LinhaDeTexto>& linhas, std::string_view termo, PontoDeBusca de,
                                  bool paraCima);

} // namespace th::sessao
