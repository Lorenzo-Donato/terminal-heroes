#pragma once

#include <cstddef>
#include <string>
#include <vector>

// Interpretação da linha de comando do labd, separada da execução para ser testável.
namespace th::app {

enum class Acao {
    Ajuda,
    Versao,
    Diagnostico,
    ImagemConstruir,
    LabCriar,
    LabExecutar,
    LabSessao,
    LabReiniciar,
    LabRemover,
    LabLimpar,
    Servir,
    CampanhaRemover,
    CampanhaSalvar,
};

struct Comando {
    Acao acao = Acao::Ajuda;
    std::string nome;                 // laboratório (lab ...)
    std::string usuario;              // lab executar, lab sessao
    std::vector<std::string> comando; // lab executar, depois de "--"
    std::string contexto;             // imagem construir
    std::size_t historico = 10000;    // servir: linhas de scrollback por terminal
    std::string campanha{};          // identidade imutável durante a conexão
};

// Limites de --historico: o bastante para ler uma sessão longa, pouco o bastante para a memória.
inline constexpr std::size_t historicoMinimo = 1000;
inline constexpr std::size_t historicoMaximo = 100000;

// Lança std::invalid_argument com uma mensagem para o usuário se a linha não fizer sentido.
Comando interpretar(const std::vector<std::string>& argumentos);

const char* textoDeUso() noexcept;

} // namespace th::app
