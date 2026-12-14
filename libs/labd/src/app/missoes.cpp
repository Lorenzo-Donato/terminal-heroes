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

void extrairArquivos(laboratorio::LaboratorioPodman& lab, const std::string& arquivo) {
    // Aplica inclusive exclusões do jogador. A raiz continua somente leitura.
    exigirSucesso(lab.executar({"root", {"find", "/home", "/srv", "-xdev", "-mindepth", "1", "-delete"},
                               {}, 30s, laboratorio::limiteSaidaPadrao, true}),
                  "não limpou áreas de trabalho / cannot clear workspace");
    exigirSucesso(lab.executar({"root", {"tar", "--extract", "--file=-", "--directory=/",
                                         "--acls", "--numeric-owner", "--same-permissions"},
                               arquivo, 30s, laboratorio::limiteSaidaPadrao, true}),
                  "não restaurou checkpoint / cannot restore checkpoint");
}

std::string capturarArquivos(laboratorio::LaboratorioPodman& lab) {
    auto resultado = lab.executar({"root", {"tar", "--create", "--file=-", "--directory=/",
                                            "--acls", "--numeric-owner", "--one-file-system", "home", "srv"},
                                   {}, 30s, processo::limiteCheckpoint, true});
    exigirSucesso(resultado, "não capturou checkpoint / cannot capture checkpoint (limit 32 MiB)");
    return std::move(resultado.saida);
}

bool conferirCopia(laboratorio::LaboratorioPodman& copia, const missao::Manifesto& m, const std::string& arquivo) {
    copia.reiniciar();
    try {
        extrairArquivos(copia, arquivo);
        const bool completa = missao::validar(copia, m, false).completa;
        copia.remover();
        return completa;
    } catch (...) {
        try { copia.remover(); } catch (...) { /* a próxima validação tenta remover novamente */ }
        throw;
    }
}

void restaurar(laboratorio::LaboratorioPodman& lab, const std::string& arquivo, bool existe) {
    processo::marcarRestauracao(lab.nome(), true);
    if (existe) { lab.reiniciar(); }
    else { lab.criar(); }
    extrairArquivos(lab, arquivo);
    processo::marcarRestauracao(lab.nome(), false);
}

void reiniciarLaboratorio(laboratorio::LaboratorioPodman& lab, const missao::Manifesto& m, bool campanha) {
    if (campanha) { processo::marcarReinicio(lab.nome(), true); }
    lab.reiniciar();
    missao::preparar(lab, m);
    if (campanha) {
        processo::apagarCheckpoint(lab.nome());
        processo::marcarReinicio(lab.nome(), false);
    }
}

void prepararLaboratorio(laboratorio::LaboratorioPodman& lab, const missao::Manifesto& m, bool campanha) {
    if (campanha && processo::reinicioPendente(lab.nome())) {
        reiniciarLaboratorio(lab, m, true);
        return;
    }
    const bool existe = lab.existe();
    const bool pendente = campanha && processo::restauracaoPendente(lab.nome());
    if (existe && lab.rodando() && !pendente) { return; }
    if (campanha) {
        if (auto arquivo = processo::lerCheckpoint(lab.nome())) {
            restaurar(lab, *arquivo, existe);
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
    if (!campanha_.empty() && (processo::restauracaoPendente(lab.nome()) || processo::reinicioPendente(lab.nome()))) {
        throw std::runtime_error("checkpoint em recuperação / checkpoint restore in progress");
    }
    const missao::ResultadoValidacao r = missao::validar(lab, m);
    const auto checkpoint = r.completa && !campanha_.empty() ? consultarCheckpoint(m) : std::optional(std::string{});
    return {r.objetivos, r.completa && checkpoint && checkpoint->empty(), r.observados, r.sondas,
            checkpoint.value_or(""), !checkpoint};
}

std::optional<std::string> SessoesDeMissao::consultarCheckpoint(const missao::Manifesto& m) {
    using Relogio = std::chrono::steady_clock;
    const std::lock_guard trava(travaMarcos_);
    auto& marco = marcos_[m.nome];
    if (marco.gravacao.valid()) {
        if (marco.gravacao.wait_for(0s) != std::future_status::ready) {
            return {};
        }
        marco.erro = marco.gravacao.get();
        marco.confirmado = marco.erro.empty();
        marco.tentarDepois = Relogio::now() + 10s;
    }
    if (marco.confirmado || Relogio::now() < marco.tentarDepois) {
        return marco.erro;
    }
    const auto anterior = missaoEmGravacao_ == m.nome ? trabalhoEmGravacao_ : std::shared_future<std::string>{};
    marco.gravacao = std::async(std::launch::async, [this, nome = m.nome, anterior] {
        if (anterior.valid()) { anterior.wait(); }
        return produzirCheckpoint(missaoDe(nome));
    });
    return {};
}

std::string SessoesDeMissao::produzirCheckpoint(const missao::Manifesto& m) {
    try {
        auto lab = laboratorioDe(m);
        const auto arquivo = capturarArquivos(lab);
        const auto nome = "th-c-" + campanha_ + "-verificacao-" + m.laboratorio.substr(3);
        laboratorio::LaboratorioPodman copia(executor_, terminais_,
            {nome, std::string(laboratorio::imagemPadrao), {}, m.host});
        if (!conferirCopia(copia, m, arquivo)) {
            throw std::runtime_error("a cópia não cumpriu os objetivos / checkpoint did not meet the objectives");
        }
        processo::gravarCheckpoint(lab.nome(), arquivo);
        return {};
    } catch (const std::exception& erro) {
        return erro.what();
    }
}

void SessoesDeMissao::terminarCheckpoint(const std::string& missao) {
    std::future<std::string> gravacao;
    std::shared_future<std::string> trabalho;
    {
        const std::lock_guard trava(travaMarcos_);
        auto marco = marcos_.extract(missao);
        if (!marco.empty()) {
            gravacao = std::move(marco.mapped().gravacao);
        }
        trabalhos_.erase(missao);
        if (missaoEmGravacao_ == missao) {
            trabalho = std::move(trabalhoEmGravacao_);
            missaoEmGravacao_.clear();
        }
    }
    // Impossível publicar o checkpoint antigo depois de apagar os arquivos do reset.
    if (gravacao.valid()) { gravacao.wait(); }
    if (trabalho.valid()) { trabalho.wait(); }
}

void SessoesDeMissao::reiniciar(const std::string& missao) {
    const missao::Manifesto& m = missaoDe(missao);
    terminarCheckpoint(missao);
    auto lab = laboratorioDe(m);
    reiniciarLaboratorio(lab, m, !campanha_.empty());
}

void SessoesDeMissao::salvarCheckpoint(const std::string& missao) {
    if (campanha_.empty()) { throw std::invalid_argument("checkpoint exige campanha / checkpoint needs a campaign"); }
    auto lab = laboratorioDe(missaoDe(missao));
    if (processo::restauracaoPendente(lab.nome()) || processo::reinicioPendente(lab.nome())) {
        throw std::runtime_error("checkpoint em recuperação / checkpoint restore in progress");
    }
    processo::gravarCheckpoint(lab.nome(), capturarArquivos(lab));
}

void SessoesDeMissao::trabalhoAlterado(const std::string& missao) {
    if (campanha_.empty()) { return; }
    const std::lock_guard trava(travaMarcos_);
    trabalhos_.try_emplace(missao, std::chrono::steady_clock::now() + 6s);
}

std::string SessoesDeMissao::gravarTrabalho(const std::string& missao) {
    try {
        salvarCheckpoint(missao);
        return {};
    } catch (const std::exception& erro) {
        return erro.what();
    }
}

// Chamado sob a trava. Um erro mantém o trabalho na fila e preserva a última captura publicada.
std::optional<std::string> SessoesDeMissao::colherTrabalho() {
    if (!trabalhoEmGravacao_.valid() || trabalhoEmGravacao_.wait_for(0s) != std::future_status::ready) {
        return {};
    }
    auto erro = trabalhoEmGravacao_.get();
    trabalhoEmGravacao_ = {};
    if (!erro.empty()) {
        trabalhos_.insert_or_assign(missaoEmGravacao_, std::chrono::steady_clock::now() + 12s);
    }
    missaoEmGravacao_.clear();
    return erro.empty() ? std::nullopt : std::optional(std::move(erro));
}

std::optional<std::string> SessoesDeMissao::salvarAutomaticamente() {
    if (campanha_.empty()) { return {}; }
    const std::lock_guard trava(travaMarcos_);
    auto erro = colherTrabalho();
    if (trabalhoEmGravacao_.valid()) { return erro; }
    const auto agora = std::chrono::steady_clock::now();
    for (auto it = trabalhos_.begin(); it != trabalhos_.end(); ++it) {
        const auto marco = marcos_.find(it->first);
        if (it->second > agora || (marco != marcos_.end() && marco->second.gravacao.valid() &&
                marco->second.gravacao.wait_for(0s) != std::future_status::ready)) {
            continue;
        }
        missaoEmGravacao_ = it->first;
        trabalhoEmGravacao_ = std::async(std::launch::async, [this, nome = it->first] { return gravarTrabalho(nome); });
        trabalhos_.erase(it);
        break;
    }
    return erro;
}

bool SessoesDeMissao::salvarAntesDeSair() {
    // O servidor e os seus PTYs já foram encerrados. Só os trabalhos de checkpoint ainda podem rodar.
    if (trabalhoEmGravacao_.valid()) { trabalhoEmGravacao_.wait(); }
    (void)colherTrabalho();
    for (auto& [nome, marco] : marcos_) {
        if (marco.gravacao.valid()) { marco.gravacao.wait(); }
    }
    bool sucesso = true;
    for (const auto& [nome, prazo] : trabalhos_) {
        if (!gravarTrabalho(nome).empty()) { sucesso = false; }
    }
    return sucesso;
}
} // namespace th::app
