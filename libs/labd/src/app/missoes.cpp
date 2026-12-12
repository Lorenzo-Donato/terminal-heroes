#include "app/missoes.hpp"

#include "missao/validador.hpp"
#include "nucleo/identificadores.hpp"
#include "processo/checkpoints.hpp"
#include "missoes_embutidas.hpp" // gerado pelo CMake a partir de content/missions/*.json

#include <stdexcept>

namespace th::app {
namespace {

using namespace std::chrono_literals;

const missao::Manifesto& missaoDe(const std::string& nome) {
    const auto& tabela = missoesConhecidas();
    const auto it = tabela.find(nome);
    if (it == tabela.end()) {
        throw std::invalid_argument("missão desconhecida");
    }
    return it->second;
}

void exigirSucesso(const nucleo::ResultadoProcesso& resultado, const char* mensagem) {
    if (!resultado.sucesso()) {
        throw std::runtime_error(std::string(mensagem) + ": " + resultado.erro.substr(0, 512));
    }
}

void restaurar(laboratorio::LaboratorioPodman& lab, std::string arquivo, bool existe) {
    processo::marcarRestauracao(lab.nome(), true);
    if (existe) { lab.reiniciar(); }
    else { lab.criar(); }
    // Aplica inclusive exclusões do jogador. A raiz continua somente leitura.
    exigirSucesso(lab.executar({"root", {"find", "/home", "/srv", "-xdev", "-mindepth", "1", "-delete"},
                               {}, 30s, laboratorio::limiteSaidaPadrao, true}),
                  "não limpou áreas de trabalho / cannot clear workspace");
    exigirSucesso(lab.executar({"root", {"tar", "--extract", "--file=-", "--directory=/",
                                         "--acls", "--numeric-owner", "--same-permissions"},
                               std::move(arquivo), 30s, laboratorio::limiteSaidaPadrao, true}),
                  "não restaurou checkpoint / cannot restore checkpoint");
    processo::marcarRestauracao(lab.nome(), false);
}

void prepararLaboratorio(laboratorio::LaboratorioPodman& lab, const missao::Manifesto& m, bool campanha) {
    const bool existe = lab.existe();
    const bool pendente = campanha && processo::restauracaoPendente(lab.nome());
    if (existe && lab.rodando() && !pendente) { return; }
    if (campanha) {
        if (auto arquivo = processo::lerCheckpoint(lab.nome())) {
            restaurar(lab, std::move(*arquivo), existe);
            return;
        }
        if (existe || pendente) {
            throw std::runtime_error("laboratório parado: não foi restaurado; reinicie explicitamente a missão / "
                                     "lab stopped: restoration unavailable; explicitly reset the mission");
        }
    }
    if (existe) { lab.reiniciar(); }
    else { lab.criar(); }
    missao::preparar(lab, m);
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
    prepararLaboratorio(lab, m, !campanha_.empty());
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
    if (!campanha_.empty() && processo::restauracaoPendente(lab.nome())) {
        throw std::runtime_error("checkpoint em recuperação / checkpoint restore in progress");
    }
    const missao::ResultadoValidacao r = missao::validar(lab, m);
    return {r.objetivos, r.completa, r.observados, r.sondas};
}

void SessoesDeMissao::reiniciar(const std::string& missao) {
    const missao::Manifesto& m = missaoDe(missao);
    auto lab = laboratorioDe(m);
    lab.reiniciar();
    missao::preparar(lab, m);
    if (!campanha_.empty()) {
        processo::apagarCheckpoint(lab.nome());
    }
}

void SessoesDeMissao::salvarCheckpoint(const std::string& missao) {
    if (campanha_.empty()) { throw std::invalid_argument("checkpoint exige campanha / checkpoint needs a campaign"); }
    auto lab = laboratorioDe(missaoDe(missao));
    if (processo::restauracaoPendente(lab.nome())) {
        throw std::runtime_error("checkpoint em recuperação / checkpoint restore in progress");
    }
    const auto resultado = lab.executar({"root", {"tar", "--create", "--file=-", "--directory=/",
                                                 "--acls", "--numeric-owner", "--one-file-system", "home", "srv"},
                                         {}, 30s, processo::limiteCheckpoint, true});
    exigirSucesso(resultado, "não capturou checkpoint / cannot capture checkpoint (limit 32 MiB)");
    processo::gravarCheckpoint(lab.nome(), resultado.saida);
}
} // namespace th::app
