#pragma once

#include "nucleo/terminal.hpp"
#include "protocolo/mensagens.hpp"
#include "sessao/sessao_terminal.hpp"

#include <chrono>
#include <cstdint>
#include <map>
#include <memory>
#include <string>
#include <string_view>
#include <vector>

// Lado labd do protocolo local: recebe pedidos (uma linha JSON cada), mantém as sessões e devolve
// as mensagens a enviar. Não sabe de stdin, sockets nem Podman: quem abre sessões é a porta abaixo.
namespace th::protocolo {

class AbridorDeSessoes {
public:
    AbridorDeSessoes() = default;
    AbridorDeSessoes(const AbridorDeSessoes&) = delete;
    AbridorDeSessoes& operator=(const AbridorDeSessoes&) = delete;
    virtual ~AbridorDeSessoes() = default;

    // Resolve a missão (laboratório, usuário, host) e abre a sessão. Lança std::invalid_argument
    // para missão desconhecida e std::runtime_error se o laboratório falhar.
    virtual std::unique_ptr<sessao::SessaoTerminal> abrir(const std::string& missao, nucleo::TamanhoTerminal tamanho) = 0;

    // Host, título e objetivos da missão, para o jogo mostrar.
    [[nodiscard]] virtual ContextoMissao contexto(const std::string& missao) = 0;

    // Confere os objetivos no laboratório da missão, de fora da sessão do jogador.
    [[nodiscard]] virtual EstadoMissao validar(const std::string& missao) = 0;

    // Volta o laboratório da missão ao estado inicial. Quem chama já fechou as sessões dela.
    virtual void reiniciar(const std::string& missao) = 0;
};

class Servidor {
public:
    static constexpr std::size_t maximoSessoes = 4;

    Servidor(AbridorDeSessoes& abridor, std::string versaoLabd);

    // Trata um pedido e devolve as respostas. Erros do cliente viram mensagens "erro", nunca exceções.
    std::vector<std::string> receber(std::string_view linha);

    // Lê a saída das sessões (esperando até `espera` no total) e devolve grades das sessões visíveis
    // que mudaram, e avisos de sessões que terminaram.
    std::vector<std::string> bombear(std::chrono::milliseconds espera);

    [[nodiscard]] std::size_t sessoes() const noexcept { return sessoes_.size(); }

private:
    struct Estado {
        std::unique_ptr<sessao::SessaoTerminal> sessao;
        std::string missao;
        std::uint64_t revisaoEnviada = 0;
        bool visivel = true;
    };

    std::vector<std::string> tratar(std::string_view linha);
    std::vector<std::string> abrir(const std::string& missao, nucleo::TamanhoTerminal tamanho);
    std::vector<std::string> reiniciar(const std::string& missao);
    std::vector<std::string> tratarSessao(const Pedido& p);
    Estado& estado(std::uint32_t id);

    AbridorDeSessoes& abridor_;
    std::string versaoLabd_;
    bool cumprimentado_ = false;
    std::uint32_t proximoId_ = 1;
    std::map<std::uint32_t, Estado> sessoes_;
};

} // namespace th::protocolo
