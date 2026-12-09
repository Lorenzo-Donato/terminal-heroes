#pragma once

#include "laboratorio/laboratorio_podman.hpp"
#include "nucleo/emulador.hpp"
#include "nucleo/processo.hpp"
#include "nucleo/terminal.hpp"
#include "protocolo/servidor.hpp"

#include <functional>
#include <map>
#include <memory>
#include <string>
#include <vector>

// Liga missões a laboratórios (M2: só a missão "treino"). O manifesto declarativo do M5 substitui
// esta tabela; o frontend continua mandando só o nome da missão.
namespace th::app {

struct Missao {
    std::string laboratorio;            // nome do laboratório (th-...)
    std::string usuario;                // quem joga
    std::string host;                   // rótulo no prompt
    std::string titulo;                 // nome no painel de objetivo
    std::vector<std::string> objetivos; // passos no painel de objetivo
};

[[nodiscard]] const std::map<std::string, Missao>& missoesConhecidas();

class SessoesDeMissao final : public protocolo::AbridorDeSessoes {
public:
    using FabricaDeEmuladores = std::function<std::unique_ptr<nucleo::EmuladorTerminal>(nucleo::TamanhoTerminal)>;

    SessoesDeMissao(nucleo::ExecutorDeProcessos& executor, nucleo::AbridorDeTerminais& terminais,
                    FabricaDeEmuladores emuladores);

    // Cria o laboratório da missão se ele ainda não existir; se existir, continua de onde parou.
    std::unique_ptr<sessao::SessaoTerminal> abrir(const std::string& missao, nucleo::TamanhoTerminal tamanho) override;
    [[nodiscard]] protocolo::ContextoMissao contexto(const std::string& missao) override;

private:
    nucleo::ExecutorDeProcessos& executor_;
    nucleo::AbridorDeTerminais& terminais_;
    FabricaDeEmuladores emuladores_;
};

} // namespace th::app
