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
    std::size_t total = 0;        // ocorrências no histórico inteiro
};

[[nodiscard]] LinhaDeTexto linhaDeTexto(const std::vector<nucleo::Celula>& celulas);

// Próxima ocorrência de `termo` (maiúsculas e minúsculas ASCII iguais) depois da linha `aPartirDe`,
// ou antes dela com `paraCima`; dá a volta no histórico quando chega ao fim. Termo vazio: nenhuma.
[[nodiscard]] Ocorrencia procurar(const std::vector<LinhaDeTexto>& linhas, std::string_view termo, std::int64_t aPartirDe,
                                  bool paraCima);

} // namespace th::sessao
