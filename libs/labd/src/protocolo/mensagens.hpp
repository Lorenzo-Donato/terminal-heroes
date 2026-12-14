#pragma once

#include "nucleo/emulador.hpp"
#include "nucleo/terminal.hpp"
#include "protocolo/teclas.hpp"

#include <cstdint>
#include <map>
#include <optional>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

// Protocolo local frontend ↔ labd (docs/arquitetura/protocolo.md): JSON, uma mensagem por linha.
// O frontend manda intenções (missão, teclas); usuário, imagem e comandos nunca vêm dele.
namespace th::protocolo {

inline constexpr int versaoProtocolo = 1;
inline constexpr std::size_t maximoLinha = 64 * 1024;  // bytes por mensagem recebida
inline constexpr std::size_t maximoTexto = 16 * 1024;  // bytes de texto por mensagem
inline constexpr std::int32_t maximoRolagem = 10000;   // linhas por pedido de rolar

class ErroProtocolo : public std::invalid_argument {
public:
    using std::invalid_argument::invalid_argument;
};

enum class TipoPedido { Ola, AbrirSessao, Teclar, Colar, Redimensionar, Rolar, Ocultar, Mostrar, Fechar, Validar, Reiniciar, Buscar, Trecho, Encerrar };

// O que o jogo mostra sobre a missão. Vem do labd, nunca do frontend: o jogo só manda o nome.
struct ContextoMissao {
    std::string host;                   // rótulo no prompt
    std::string titulo;                 // nome da missão no painel de objetivo
    std::vector<std::string> objetivos; // passos mostrados no painel
    bool validavel = false;             // o labd sabe conferir os objetivos (pedido validar)
    std::vector<std::string> dicas;     // da mais vaga à mais direta
    std::string terminal{};            // identidade do terminal físico
    std::string usuario{};
    std::string papel{};
};

// Resultado de conferir os objetivos de uma missão no laboratório (ADR 0006).
struct EstadoMissao {
    std::vector<bool> objetivos;
    bool completa = false;
    std::vector<bool> observados{};
    std::map<std::string, bool> sondas{};
    std::string erroCheckpoint{};
    bool checkpointPendente = false;
};

struct Pedido {
    TipoPedido tipo = TipoPedido::Ola;
    int versao = 0;               // ola
    std::string missao;           // abrir_sessao, validar e reiniciar
    std::string terminal;         // identidade opcional em abrir_sessao
    std::uint32_t sessao = 0;     // demais pedidos
    std::string texto;            // teclar (texto digitado) e colar
    std::string tecla;            // teclar (tecla especial)
    Modificadores modificadores;  // teclar
    nucleo::TamanhoTerminal tamanho; // abrir_sessao e redimensionar
    std::int32_t linhas = 0;      // rolar: < 0 sobe no histórico, > 0 desce
    bool fim = false;             // rolar: volta ao fim do histórico
    bool paraCima = true;         // buscar: direção
    std::uint32_t de = 0;         // trecho: primeira linha do histórico
    std::uint32_t ate = 0;        // trecho: última linha (inclusive)
};

inline constexpr std::size_t maximoBusca = 256; // bytes do termo de busca

// Lança ErroProtocolo com uma mensagem curta se a linha não for um pedido válido.
[[nodiscard]] Pedido interpretarPedido(std::string_view linha);

[[nodiscard]] std::string mensagemOla(std::string_view versaoLabd);
[[nodiscard]] std::string mensagemSessaoAberta(std::uint32_t sessao, const ContextoMissao& contexto, nucleo::TamanhoTerminal t,
                                              std::string_view missao = {});
[[nodiscard]] std::string mensagemSessaoEncerrada(std::uint32_t sessao, int codigo);
[[nodiscard]] std::string mensagemErro(std::string_view motivo, std::uint32_t sessao = 0, std::string_view terminal = {});
[[nodiscard]] std::string mensagemValidacao(std::string_view missao, const EstadoMissao& estado,
                                             std::uint32_t sessao, std::uint32_t revisao);
[[nodiscard]] std::string mensagemMissaoReiniciada(std::string_view missao);
[[nodiscard]] std::string mensagemFalhaAutosave(std::string_view motivo);

// Resultado de uma busca no histórico: linha (-1 = nada), coluna, comprimento, índice e total.
[[nodiscard]] std::string mensagemBusca(std::uint32_t sessao, std::string_view termo, const nucleo::ResultadoBusca& o);
// Texto de linhas do histórico, a partir da linha `de` (para copiar além da tela).
[[nodiscard]] std::string mensagemTrecho(std::uint32_t sessao, std::uint64_t de, const std::vector<std::string>& linhas);

// Grade em trechos: cada linha é uma lista de trechos com o mesmo estilo, cada um com a coluna
// inicial ("c"), o texto ("t"), as cores ("f" e "b", "#rrggbb", ausentes = padrão do tema), os
// bits de estilo ("e") e, para caracteres largos, a largura ("l": 2).
[[nodiscard]] std::string mensagemGrade(std::uint32_t sessao, std::uint64_t revisao, const nucleo::Grade& grade);
// Quando as dimensões coincidem e menos da metade das linhas mudou, envia apenas {"i", "t"} em "alteradas".
[[nodiscard]] std::string mensagemGradeIncremental(std::uint32_t sessao, std::uint64_t revisao,
                                                   const nucleo::Grade& grade,
                                                   const std::optional<nucleo::Grade>& anterior);

} // namespace th::protocolo
