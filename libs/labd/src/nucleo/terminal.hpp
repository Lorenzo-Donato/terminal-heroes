#pragma once

#include <chrono>
#include <cstdint>
#include <memory>
#include <optional>
#include <string>
#include <string_view>
#include <vector>

// Portas de terminal interativo (ADR 0003 e 0007). Uma sessão do jogador é um processo ligado a um
// pseudoterminal: bytes entram como teclas e saem como saída do terminal. O adaptador POSIX fica em
// processo/; quem usa a porta não sabe se há um PTY local, um contêiner ou uma VM do outro lado.
// Só biblioteca padrão.
namespace th::nucleo {

struct TamanhoTerminal {
    std::uint16_t colunas = 80;
    std::uint16_t linhas = 24;

    friend bool operator==(const TamanhoTerminal&, const TamanhoTerminal&) = default;
};

inline constexpr std::uint16_t minimoColunas = 10;
inline constexpr std::uint16_t minimoLinhas = 2;
inline constexpr std::uint16_t maximoDimensao = 1000;

[[nodiscard]] constexpr bool tamanhoValido(TamanhoTerminal t) noexcept {
    return t.colunas >= minimoColunas && t.linhas >= minimoLinhas && t.colunas <= maximoDimensao &&
           t.linhas <= maximoDimensao;
}

struct PedidoTerminal {
    std::vector<std::string> argumentos; // argv completo, sem shell; argumentos[0] é procurado no PATH
    TamanhoTerminal tamanho;
};

class CanalTerminal {
public:
    CanalTerminal() = default;
    CanalTerminal(const CanalTerminal&) = delete;
    CanalTerminal& operator=(const CanalTerminal&) = delete;
    virtual ~CanalTerminal() = default;

    // Envia bytes como se fossem digitados (inclui controles como "\x03" para Ctrl+C).
    // Depois que o processo terminou, os bytes são descartados.
    virtual void escrever(std::string_view bytes) = 0;

    // Espera até `espera` por saída e devolve o que chegou ("" se nada chegou).
    virtual std::string ler(std::chrono::milliseconds espera) = 0;

    // Muda o tamanho do terminal; o processo recebe SIGWINCH. Lança std::invalid_argument se inválido.
    virtual void redimensionar(TamanhoTerminal tamanho) = 0;

    [[nodiscard]] virtual bool ativo() = 0;

    // Código de saída quando o processo terminou (128 + sinal se morto por sinal).
    [[nodiscard]] virtual std::optional<int> codigoSaida() = 0;

    // Encerra o processo (e o grupo dele) se ainda estiver ativo e devolve o código de saída.
    // Idempotente.
    virtual int encerrar() = 0;
};

class AbridorDeTerminais {
public:
    AbridorDeTerminais() = default;
    AbridorDeTerminais(const AbridorDeTerminais&) = delete;
    AbridorDeTerminais& operator=(const AbridorDeTerminais&) = delete;
    virtual ~AbridorDeTerminais() = default;

    // Inicia o processo ligado a um terminal novo. Programa inexistente vira um canal que termina
    // com código 127. Lança std::invalid_argument para pedidos malformados e std::runtime_error
    // se o sistema não conseguir criar o terminal.
    virtual std::unique_ptr<CanalTerminal> abrir(const PedidoTerminal& pedido) = 0;
};

} // namespace th::nucleo
