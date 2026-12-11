#include "app/missoes.hpp"

#include "missao/validador.hpp"
#include "nucleo/identificadores.hpp"
#include "missoes_embutidas.hpp" // gerado pelo CMake a partir de content/missions/*.json

#include <stdexcept>

namespace th::app {
namespace {

const missao::Manifesto& missaoDe(const std::string& nome) {
    const auto& tabela = missoesConhecidas();
    const auto it = tabela.find(nome);
    if (it == tabela.end()) {
        throw std::invalid_argument("missão desconhecida");
    }
    return it->second;
}

} // namespace

const std::map<std::string, missao::Manifesto>& missoesConhecidas() {
    static const std::map<std::string, missao::Manifesto> tabela = [] {
        std::map<std::string, missao::Manifesto> lidas;
        for (const std::string_view conteudo : manifestosEmbutidos) {
            missao::Manifesto m = missao::lerManifesto(conteudo);
            const std::string nome = m.nome;
            if (!lidas.emplace(nome, std::move(m)).second) {
                throw missao::ErroManifesto("duas missões chamadas " + nome);
            }
        }
        return lidas;
    }();
    return tabela;
}

SessoesDeMissao::SessoesDeMissao(nucleo::ExecutorDeProcessos& executor, nucleo::AbridorDeTerminais& terminais,
                                 FabricaDeEmuladores emuladores, std::string campanha)
    : executor_(executor), terminais_(terminais), emuladores_(std::move(emuladores)), campanha_(std::move(campanha)) {
    if (!campanha_.empty() && !nucleo::campanhaValida(campanha_)) {
        throw std::invalid_argument("campanha inválida / invalid campaign ID");
    }
}

laboratorio::LaboratorioPodman SessoesDeMissao::laboratorioDe(const missao::Manifesto& m) {
    const auto nome = campanha_.empty() ? m.laboratorio : "th-c-" + campanha_ + "-" + m.laboratorio.substr(3);
    return {executor_, terminais_, {nome, std::string(laboratorio::imagemPadrao), {}, m.host}};
}

std::unique_ptr<sessao::SessaoTerminal> SessoesDeMissao::abrir(const std::string& missao,
                                                               nucleo::TamanhoTerminal tamanho,
                                                               std::string_view terminal) {
    const missao::Manifesto& m = missaoDe(missao);
    const auto perfil = missao::perfilTerminal(m, terminal);
    auto lab = laboratorioDe(m);
    if (!lab.existe()) {
        lab.criar();
        missao::preparar(lab, m);
    } else if (!lab.rodando()) {
        if (!campanha_.empty()) {
            throw std::runtime_error("laboratório parado: não foi restaurado; reinicie explicitamente a missão / "
                                     "lab stopped: restoration unavailable; explicitly reset the mission");
        }
        // O computador (ou o WSL) desligou: o que havia nas áreas em memória se perdeu.
        lab.reiniciar();
        missao::preparar(lab, m);
    }
    return std::make_unique<sessao::SessaoTerminal>(lab.abrirSessao(perfil.usuario, tamanho), emuladores_(tamanho), tamanho);
}

protocolo::ContextoMissao SessoesDeMissao::contexto(const std::string& missao, std::string_view terminal) {
    const missao::Manifesto& m = missaoDe(missao);
    const auto perfil = missao::perfilTerminal(m, terminal);
    protocolo::ContextoMissao c{m.host, m.titulo, {}, m.validavel(), m.dicas, perfil.id, perfil.usuario, perfil.papel};
    for (const auto& objetivo : m.objetivos) {
        c.objetivos.push_back(objetivo.texto);
    }
    return c;
}

protocolo::EstadoMissao SessoesDeMissao::validar(const std::string& missao) {
    const missao::Manifesto& m = missaoDe(missao);
    auto lab = laboratorioDe(m);
    if (!lab.existe()) {
        return {std::vector<bool>(m.objetivos.size(), false), false};
    }
    const missao::ResultadoValidacao r = missao::validar(lab, m);
    return {r.objetivos, r.completa, r.observados, r.sondas};
}

void SessoesDeMissao::reiniciar(const std::string& missao) {
    const missao::Manifesto& m = missaoDe(missao);
    auto lab = laboratorioDe(m);
    lab.reiniciar();
    missao::preparar(lab, m);
}

} // namespace th::app
