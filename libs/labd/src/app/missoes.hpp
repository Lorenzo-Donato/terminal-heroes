#pragma once

#include "laboratorio/laboratorio_podman.hpp"
#include "missao/manifesto.hpp"
#include "nucleo/emulador.hpp"
#include "nucleo/processo.hpp"
#include "nucleo/terminal.hpp"
#include "protocolo/servidor.hpp"

#include <functional>
#include <chrono>
#include <future>
#include <map>
#include <memory>
#include <mutex>
#include <optional>
#include <string>

// Liga missões a laboratórios pelos manifestos de content/missions (ADR 0006), embutidos no labd na
// compilação. O frontend continua mandando só o nome da missão.
namespace th::app {

// As missões conhecidas, pelo nome. Lança missao::ErroManifesto se um manifesto embutido for inválido.
[[nodiscard]] const std::map<std::string, missao::Manifesto>& missoesConhecidas();

class SessoesDeMissao final : public protocolo::AbridorDeSessoes {
public:
    using FabricaDeEmuladores = std::function<std::unique_ptr<nucleo::EmuladorTerminal>(nucleo::TamanhoTerminal)>;

    SessoesDeMissao(nucleo::ExecutorDeProcessos& executor, nucleo::AbridorDeTerminais& terminais,
                    FabricaDeEmuladores emuladores, std::string campanha = {});

    // Cria e prepara o laboratório da missão se ele ainda não existir; se existir, continua de onde parou.
    std::unique_ptr<sessao::SessaoTerminal> abrir(const std::string& missao, nucleo::TamanhoTerminal tamanho,
                                                std::string_view terminal) override;
    [[nodiscard]] protocolo::ContextoMissao contexto(const std::string& missao, std::string_view terminal) override;
    [[nodiscard]] protocolo::EstadoMissao validar(const std::string& missao) override;
    void reiniciar(const std::string& missao) override;
    void salvarCheckpoint(const std::string& missao);
    void trabalhoAlterado(const std::string& missao) override;
    [[nodiscard]] std::optional<std::string> salvarAutomaticamente();
    [[nodiscard]] bool salvarAntesDeSair();

private:
    laboratorio::LaboratorioPodman laboratorioDe(const missao::Manifesto& m);
    std::optional<std::string> consultarCheckpoint(const missao::Manifesto& m);
    std::string produzirCheckpoint(const missao::Manifesto& m);
    void terminarCheckpoint(const std::string& missao);
    std::string gravarTrabalho(const std::string& missao);
    std::optional<std::string> colherTrabalho();

    struct MarcoConclusao {
        bool confirmado = false;
        std::chrono::steady_clock::time_point tentarDepois{};
        std::string erro;
        std::future<std::string> gravacao;
    };

    nucleo::ExecutorDeProcessos& executor_;
    nucleo::AbridorDeTerminais& terminais_;
    FabricaDeEmuladores emuladores_;
    std::string campanha_;
    std::mutex travaMarcos_;
    std::map<std::string, MarcoConclusao> marcos_;
    std::map<std::string, std::chrono::steady_clock::time_point> trabalhos_;
    std::string missaoEmGravacao_;
    std::shared_future<std::string> trabalhoEmGravacao_;
};

} // namespace th::app
