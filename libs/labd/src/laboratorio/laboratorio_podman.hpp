#pragma once

#include "laboratorio/comando_podman.hpp"
#include "laboratorio/laboratorio.hpp"
#include "nucleo/processo.hpp"

#include <string>
#include <string_view>
#include <vector>

// Backend Podman rootless (ADR 0004). Toda chamada ao Podman passa pela porta ExecutorDeProcessos,
// o que permite testar esta classe com um executor falso e, na integração, com o Podman real.
namespace th::laboratorio {

inline constexpr std::string_view imagemPadrao = "localhost/terminal-heroes/lab-debian:0.1";

class LaboratorioPodman final : public Laboratorio {
public:
    LaboratorioPodman(nucleo::ExecutorDeProcessos& executor, EspecificacaoLaboratorio especificacao);

    [[nodiscard]] const std::string& nome() const noexcept override { return especificacao_.nome; }
    [[nodiscard]] bool existe() override;
    void criar() override;
    nucleo::ResultadoProcesso executar(const Execucao& execucao) override;
    void reiniciar() override;
    void remover() override;

private:
    nucleo::ResultadoProcesso podman(std::vector<std::string> argumentos, std::chrono::milliseconds prazo);

    nucleo::ExecutorDeProcessos& executor_;
    EspecificacaoLaboratorio especificacao_;
};

// Remove todos os laboratórios com o rótulo do jogo (sobras de execuções interrompidas).
// Devolve os nomes removidos.
std::vector<std::string> limparOrfaos(nucleo::ExecutorDeProcessos& executor);

[[nodiscard]] bool imagemExiste(nucleo::ExecutorDeProcessos& executor, const std::string& tag);

// Constrói a imagem a partir de um diretório absoluto. Lança ErroLaboratorio se o build falhar.
void construirImagem(nucleo::ExecutorDeProcessos& executor, const std::string& tag, const std::string& contexto);

} // namespace th::laboratorio
