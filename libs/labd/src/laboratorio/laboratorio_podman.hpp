#pragma once

#include "laboratorio/comando_podman.hpp"
#include "laboratorio/laboratorio.hpp"
#include "nucleo/processo.hpp"
#include "nucleo/terminal.hpp"

#include <string>
#include <string_view>
#include <vector>

// Backend Podman rootless (ADR 0004). Antes da primeira operação confere que o Podman é rootless de
// verdade, e antes de reusar ou remover um contêiner pelo nome confere que ele tem o rótulo do jogo.
// Toda chamada ao Podman passa pelas portas ExecutorDeProcessos
// (comandos) e AbridorDeTerminais (sessões), o que permite testar esta classe com adaptadores falsos
// e, na integração, com o Podman real.
namespace th::laboratorio {

inline constexpr std::string_view imagemPadrao = "localhost/terminal-heroes/lab-debian:0.3";
inline constexpr std::string_view hostPadrao = "antarctica"; // penguin@antarctica:~$

class LaboratorioPodman final : public Laboratorio {
public:
    LaboratorioPodman(nucleo::ExecutorDeProcessos& executor, nucleo::AbridorDeTerminais& terminais,
                      EspecificacaoLaboratorio especificacao);

    [[nodiscard]] const std::string& nome() const noexcept override { return especificacao_.nome; }
    [[nodiscard]] bool existe() override;
    // Um laboratório parado perdeu as áreas graváveis, que ficam em memória (ADR 0010).
    [[nodiscard]] bool rodando();
    // Estado do contêiner em texto ("false exited oom=true saida=137"), para diagnóstico.
    [[nodiscard]] std::string estado();
    void criar() override;
    nucleo::ResultadoProcesso executar(const Execucao& execucao) override;
    std::unique_ptr<nucleo::CanalTerminal> abrirSessao(const std::string& usuario,
                                                       nucleo::TamanhoTerminal tamanho) override;
    void reiniciar() override;
    void remover() override;

private:
    nucleo::ResultadoProcesso podman(std::vector<std::string> argumentos, std::chrono::milliseconds prazo);
    void exigirNosso();

    nucleo::ExecutorDeProcessos& executor_;
    nucleo::AbridorDeTerminais& terminais_;
    EspecificacaoLaboratorio especificacao_;
    bool rootlessConferido_ = false;
    std::string id_; // ID do contêiner, depois de conferido o rótulo; vazio = não conferido
};

// Lança ErroLaboratorio se o Podman não for rootless de verdade (veja rootlessConfirmado).
void exigirRootless(nucleo::ExecutorDeProcessos& executor);

// Remove os laboratórios com o rótulo do jogo (sobras de execuções interrompidas, de testes ou de
// missões que não existem mais), menos os de `manter`, depois de conferir que o Podman é rootless.
// Devolve os nomes removidos.
// Campanhas (prefixo th-c-) são preservadas mesmo fora de manter: não são órfãos globais.
std::vector<std::string> limparOrfaos(nucleo::ExecutorDeProcessos& executor, const std::vector<std::string>& manter = {});

// Descarte explícito de uma identidade. O chamador deve manter a trava da campanha.
std::vector<std::string> removerCampanha(nucleo::ExecutorDeProcessos& executor,
                                        nucleo::AbridorDeTerminais& terminais, std::string_view campanha);

[[nodiscard]] bool imagemExiste(nucleo::ExecutorDeProcessos& executor, const std::string& tag);

// Constrói a imagem a partir de um diretório absoluto. Lança ErroLaboratorio se o build falhar.
void construirImagem(nucleo::ExecutorDeProcessos& executor, const std::string& tag, const std::string& contexto);

} // namespace th::laboratorio
