#pragma once

#include "nucleo/emulador.hpp"

#include <cstddef>
#include <memory>
#include <string>

// Adaptador da porta EmuladorTerminal com a libghostty-vt (ADR 0003). Uma instância por sessão.
// Só existe quando o labd é compilado com TH_GHOSTTY=ON (precisa do Zig para compilar a biblioteca).
namespace th::vt {

class EmuladorGhostty final : public nucleo::EmuladorTerminal {
public:
    // Scrollback guardado pela biblioteca por padrão (labd servir --historico muda).
    static constexpr std::size_t linhasDeHistorico = 10000;

    // Lança std::invalid_argument se o tamanho for inválido e std::runtime_error se a biblioteca falhar.
    explicit EmuladorGhostty(nucleo::TamanhoTerminal tamanho, std::size_t historico = linhasDeHistorico);
    ~EmuladorGhostty() override;

    void alimentar(std::string_view bytes) override;
    void redimensionar(nucleo::TamanhoTerminal tamanho) override;
    bool rolar(std::int32_t linhas) override;
    bool rolarParaFim() override;
    [[nodiscard]] nucleo::Grade grade() override;
    [[nodiscard]] nucleo::Rolagem rolagem() override;
    [[nodiscard]] std::string respostas() override;
    [[nodiscard]] nucleo::ResultadoBusca buscar(std::string_view termo, bool paraCima) override;
    [[nodiscard]] std::string codificarColagem(std::string texto) override;

    // Usada pelo callback de write_pty da biblioteca; não chame diretamente.
    void anotarResposta(const std::uint8_t* dados, std::size_t tamanho);

private:
    struct Estado;
    std::unique_ptr<Estado> estado_;
    nucleo::TamanhoTerminal tamanho_;
    std::string respostas_;
};

} // namespace th::vt
