#include "app/missoes.hpp"

#include <stdexcept>

namespace th::app {
namespace {

const Missao& missaoDe(const std::string& nome) {
    const auto& tabela = missoesConhecidas();
    const auto it = tabela.find(nome);
    if (it == tabela.end()) {
        throw std::invalid_argument("missão desconhecida");
    }
    return it->second;
}

} // namespace

const std::map<std::string, Missao>& missoesConhecidas() {
    static const std::map<std::string, Missao> tabela{
        {"treino",
         {"th-treino",
          "penguin",
          std::string(laboratorio::hostPadrao),
          "Primeiro contato",
          {"Descubra quem você é: whoami", "Veja onde você está: pwd", "Olhe o que tem aqui: ls"}}},
    };
    return tabela;
}

SessoesDeMissao::SessoesDeMissao(nucleo::ExecutorDeProcessos& executor, nucleo::AbridorDeTerminais& terminais,
                                 FabricaDeEmuladores emuladores)
    : executor_(executor), terminais_(terminais), emuladores_(std::move(emuladores)) {}

std::unique_ptr<sessao::SessaoTerminal> SessoesDeMissao::abrir(const std::string& missao,
                                                               nucleo::TamanhoTerminal tamanho) {
    const Missao& m = missaoDe(missao);
    laboratorio::LaboratorioPodman lab(executor_, terminais_,
                                       {m.laboratorio, std::string(laboratorio::imagemPadrao), {}, m.host});
    if (!lab.existe()) {
        lab.criar();
    }
    return std::make_unique<sessao::SessaoTerminal>(lab.abrirSessao(m.usuario, tamanho), emuladores_(tamanho), tamanho);
}

protocolo::ContextoMissao SessoesDeMissao::contexto(const std::string& missao) {
    const Missao& m = missaoDe(missao);
    return {m.host, m.titulo, m.objetivos};
}

} // namespace th::app
