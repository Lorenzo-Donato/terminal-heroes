#pragma once

#include "nucleo/emulador.hpp"
#include "nucleo/terminal.hpp"

#include <chrono>
#include <cstdint>
#include <memory>
#include <string_view>

// Uma sessão de terminal do jogador: o processo (CanalTerminal) e a tela (EmuladorTerminal)
// andam juntos. É o que o protocolo local expõe à Godot (M2). Depende só das portas do nucleo.
namespace th::sessao {

class SessaoTerminal {
public:
    // Lança std::invalid_argument se canal ou emulador forem nulos.
    SessaoTerminal(std::unique_ptr<nucleo::CanalTerminal> canal, std::unique_ptr<nucleo::EmuladorTerminal> emulador,
                   nucleo::TamanhoTerminal tamanho);

    // Lê o que o processo escreveu (até `espera`), atualiza a tela e devolve ao processo as
    // respostas do terminal. Devolve true se a tela mudou.
    bool bombear(std::chrono::milliseconds espera);

    // Envia bytes de teclado ao processo. Como num terminal comum, digitar traz a vista de volta
    // ao fim do histórico.
    void teclar(std::string_view bytes);

    // Move a vista pelo histórico (linhas < 0 sobe). Devolve true se a tela mudou.
    bool rolar(std::int32_t linhas);
    bool rolarParaFim();

    // Muda o tamanho do processo e da tela juntos.
    void redimensionar(nucleo::TamanhoTerminal tamanho);

    [[nodiscard]] nucleo::Grade grade() { return emulador_->grade(); }
    [[nodiscard]] nucleo::TamanhoTerminal tamanho() const noexcept { return tamanho_; }
    // Aumenta a cada mudança de tela: o frontend só redesenha quando a revisão muda.
    [[nodiscard]] std::uint64_t revisao() const noexcept { return revisao_; }
    [[nodiscard]] bool ativa() { return canal_->ativo(); }

    // Encerra o processo e devolve o código de saída.
    int encerrar();

private:
    std::unique_ptr<nucleo::CanalTerminal> canal_;
    std::unique_ptr<nucleo::EmuladorTerminal> emulador_;
    nucleo::TamanhoTerminal tamanho_;
    std::uint64_t revisao_ = 0;
};

} // namespace th::sessao
