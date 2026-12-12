#include "laboratorio/laboratorio_podman.hpp"

#include <algorithm>

#include "nucleo/identificadores.hpp"

#include <sstream>
#include <stdexcept>
#include <utility>

namespace th::laboratorio {
namespace {

using namespace std::chrono_literals;

constexpr auto prazoCurto = 30s;
constexpr auto prazoBuild = 600s;

nucleo::ResultadoProcesso rodar(nucleo::ExecutorDeProcessos& executor, std::vector<std::string> argumentos,
                                std::chrono::milliseconds prazo, std::string entrada = {},
                                std::size_t limiteSaida = 1024 * 1024) {
    nucleo::PedidoProcesso pedido;
    pedido.limiteSaida = limiteSaida;
    pedido.argumentos = std::move(argumentos);
    pedido.prazo = prazo;
    pedido.entrada = std::move(entrada);
    return executor.executar(pedido);
}

[[noreturn]] void falhar(std::string_view acao, const nucleo::ResultadoProcesso& resultado) {
    // O fim do stderr costuma trazer a causa; o começo, avisos.
    const std::size_t tamanho = resultado.erro.size();
    std::string detalhe = resultado.erro.substr(tamanho > 500 ? tamanho - 500 : 0);
    if (resultado.estourouPrazo) {
        detalhe = "prazo esgotado";
    }
    throw ErroLaboratorio(std::string(acao) + " falhou (código " + std::to_string(resultado.codigo) + "): " + detalhe);
}

// `podman container exists` e `image exists` usam 0 para sim, 1 para não e outro código para erro.
bool simOuNao(std::string_view acao, const nucleo::ResultadoProcesso& resultado) {
    if (resultado.codigo == 0 || resultado.codigo == 1) {
        return resultado.codigo == 0 && !resultado.estourouPrazo;
    }
    falhar(acao, resultado);
}

} // namespace

LaboratorioPodman::LaboratorioPodman(nucleo::ExecutorDeProcessos& executor, nucleo::AbridorDeTerminais& terminais,
                                     EspecificacaoLaboratorio especificacao)
    : executor_(executor), terminais_(terminais), especificacao_(std::move(especificacao)) {
    argumentosCriar(especificacao_); // valida nome, imagem e limites já na construção
}

nucleo::ResultadoProcesso LaboratorioPodman::podman(std::vector<std::string> argumentos,
                                                     std::chrono::milliseconds prazo) {
    return rodar(executor_, std::move(argumentos), prazo);
}

void exigirRootless(nucleo::ExecutorDeProcessos& executor) {
    const nucleo::ResultadoProcesso resultado = rodar(executor, argumentosAmbiente(), prazoCurto);
    if (!resultado.sucesso()) {
        falhar("consultar o Podman", resultado);
    }
    if (!rootlessConfirmado(resultado.saida)) {
        throw ErroLaboratorio("o Podman não está rootless: o labd só cria laboratórios com Podman rootless, "
                              "rodando como usuário comum (ADR 0004)");
    }
}

// Existe e é do jogo: guarda o ID. Existe e não é do jogo: recusa, sem tocar no contêiner.
bool LaboratorioPodman::existe() {
    if (!rootlessConferido_) {
        exigirRootless(executor_);
        rootlessConferido_ = true;
    }
    id_.clear();
    if (!simOuNao("verificar laboratório", podman(argumentosExiste(nome()), prazoCurto))) {
        return false;
    }
    const nucleo::ResultadoProcesso resultado = podman(argumentosInspecionar(nome()), prazoCurto);
    if (!resultado.sucesso()) {
        falhar("inspecionar laboratório", resultado);
    }
    Inspecao inspecao;
    try {
        inspecao = lerInspecao(resultado.saida);
    } catch (const std::invalid_argument&) {
        throw ErroLaboratorio("inspecionar laboratório devolveu uma saída inesperada");
    }
    if (!inspecao.doJogo) {
        throw ErroLaboratorio("já existe um contêiner chamado " + nome() +
                              " que não foi criado pelo Terminal Heroes; o labd não mexe nele");
    }
    id_ = inspecao.id;
    return true;
}

void LaboratorioPodman::exigirNosso() {
    if (id_.empty() && !existe()) {
        throw ErroLaboratorio("laboratório " + nome() + " não existe");
    }
}

bool LaboratorioPodman::rodando() {
    exigirNosso();
    const nucleo::ResultadoProcesso resultado = podman(argumentosRodando(nome()), prazoCurto);
    if (!resultado.sucesso()) {
        falhar("consultar laboratório", resultado);
    }
    return resultado.saida.starts_with("true");
}

std::string LaboratorioPodman::estado() {
    const nucleo::ResultadoProcesso resultado = podman(argumentosRodando(nome()), prazoCurto);
    std::string texto = resultado.sucesso() ? resultado.saida : resultado.erro;
    texto.erase(texto.find_last_not_of(" \n") + 1);
    return texto;
}

void LaboratorioPodman::criar() {
    if (existe()) {
        throw ErroLaboratorio("laboratório " + nome() + " já existe");
    }
    const nucleo::ResultadoProcesso resultado = podman(argumentosCriar(especificacao_), prazoCurto);
    if (!resultado.sucesso()) {
        falhar("criar laboratório", resultado);
    }
    id_.clear(); // a próxima operação confere o rótulo de novo
}

nucleo::ResultadoProcesso LaboratorioPodman::executar(const Execucao& execucao) {
    auto argumentos = argumentosExecutar(nome(), execucao.usuario, execucao.comando, false, execucao.naRaiz);
    if (!execucao.entrada.empty()) {
        // Sem --interactive o podman exec não repassa o stdin ao comando.
        argumentos.insert(argumentos.begin() + 2, "--interactive");
    }
    exigirNosso();
    nucleo::ResultadoProcesso resultado = rodar(executor_, std::move(argumentos), execucao.prazo,
                                                execucao.entrada, execucao.limiteSaida);
    // 125: erro do próprio podman exec (laboratório parado ou inexistente), não do comando.
    if (resultado.codigo == 125) {
        falhar("executar no laboratório", resultado);
    }
    return resultado;
}

std::unique_ptr<nucleo::CanalTerminal> LaboratorioPodman::abrirSessao(const std::string& usuario,
                                                                      nucleo::TamanhoTerminal tamanho) {
    auto argumentos = argumentosSessao(nome(), usuario); // valida o usuário antes de tocar no Podman
    id_.clear(); // uma sessão nova sempre confere de novo
    exigirNosso();
    return terminais_.abrir({std::move(argumentos), tamanho});
}

void LaboratorioPodman::reiniciar() {
    remover();
    criar();
}

void LaboratorioPodman::remover() {
    if (!existe()) {
        return;
    }
    const nucleo::ResultadoProcesso resultado = podman(argumentosRemoverPorId(id_), prazoCurto);
    id_.clear();
    if (!resultado.sucesso()) {
        falhar("remover laboratório", resultado);
    }
}

std::vector<std::string> limparOrfaos(nucleo::ExecutorDeProcessos& executor, const std::vector<std::string>& manter) {
    exigirRootless(executor);
    const nucleo::ResultadoProcesso lista = rodar(executor, argumentosListar(), prazoCurto);
    if (!lista.sucesso()) {
        falhar("listar laboratórios", lista);
    }
    std::vector<std::string> removidos;
    std::istringstream linhas(lista.saida);
    for (std::string nome; std::getline(linhas, nome);) {
        const bool mantido = nome.starts_with("th-c-") || std::find(manter.begin(), manter.end(), nome) != manter.end();
        if (!mantido && nucleo::nomeLaboratorioValido(nome) && rodar(executor, argumentosRemover(nome), prazoCurto).sucesso()) {
            removidos.push_back(nome);
        }
    }
    return removidos;
}

bool imagemExiste(nucleo::ExecutorDeProcessos& executor, const std::string& tag) {
    return simOuNao("verificar imagem", rodar(executor, argumentosImagemExiste(tag), prazoCurto));
}

std::vector<std::string> removerCampanha(nucleo::ExecutorDeProcessos& executor,
                                        nucleo::AbridorDeTerminais& terminais, std::string_view campanha) {
    if (!nucleo::campanhaValida(campanha)) {
        throw std::invalid_argument("campanha inválida / invalid campaign ID");
    }
    exigirRootless(executor);
    const auto lista = rodar(executor, argumentosListar(), prazoCurto);
    if (!lista.sucesso()) { falhar("listar laboratórios / list laboratories", lista); }
    const std::string prefixo = "th-c-" + std::string(campanha) + "-";
    std::vector<std::string> removidos;
    std::istringstream linhas(lista.saida);
    for (std::string nome; std::getline(linhas, nome);) {
        if (!nome.starts_with(prefixo) || !nucleo::nomeLaboratorioValido(nome)) { continue; }
        LaboratorioPodman lab(executor, terminais, {nome, std::string(imagemPadrao), {}, std::string(hostPadrao)});
        lab.remover(); // confere rótulo e remove pelo ID inspecionado
        removidos.push_back(nome);
    }
    return removidos;
}

void construirImagem(nucleo::ExecutorDeProcessos& executor, const std::string& tag, const std::string& contexto) {
    const nucleo::ResultadoProcesso resultado = rodar(executor, argumentosConstruirImagem(tag, contexto), prazoBuild, {},
                                                         64 * 1024 * 1024);
    if (!resultado.sucesso()) {
        falhar("construir imagem", resultado);
    }
}

} // namespace th::laboratorio
