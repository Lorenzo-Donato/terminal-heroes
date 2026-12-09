#include "laboratorio/laboratorio_podman.hpp"

#include "nucleo/identificadores.hpp"

#include <sstream>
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

bool LaboratorioPodman::existe() {
    return simOuNao("verificar laboratório", podman(argumentosExiste(nome()), prazoCurto));
}

void LaboratorioPodman::criar() {
    if (existe()) {
        throw ErroLaboratorio("laboratório " + nome() + " já existe");
    }
    const nucleo::ResultadoProcesso resultado = podman(argumentosCriar(especificacao_), prazoCurto);
    if (!resultado.sucesso()) {
        falhar("criar laboratório", resultado);
    }
}

nucleo::ResultadoProcesso LaboratorioPodman::executar(const Execucao& execucao) {
    auto argumentos = argumentosExecutar(nome(), execucao.usuario, execucao.comando, false);
    nucleo::ResultadoProcesso resultado = rodar(executor_, std::move(argumentos), execucao.prazo, execucao.entrada);
    // 125: erro do próprio podman exec (laboratório parado ou inexistente), não do comando.
    if (resultado.codigo == 125) {
        falhar("executar no laboratório", resultado);
    }
    return resultado;
}

std::unique_ptr<nucleo::CanalTerminal> LaboratorioPodman::abrirSessao(const std::string& usuario,
                                                                      nucleo::TamanhoTerminal tamanho) {
    auto argumentos = argumentosSessao(nome(), usuario); // valida o usuário antes de tocar no Podman
    if (!existe()) {
        throw ErroLaboratorio("laboratório " + nome() + " não existe");
    }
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
    const nucleo::ResultadoProcesso resultado = podman(argumentosRemover(nome()), prazoCurto);
    if (!resultado.sucesso()) {
        falhar("remover laboratório", resultado);
    }
}

std::vector<std::string> limparOrfaos(nucleo::ExecutorDeProcessos& executor) {
    const nucleo::ResultadoProcesso lista = rodar(executor, argumentosListar(), prazoCurto);
    if (!lista.sucesso()) {
        falhar("listar laboratórios", lista);
    }
    std::vector<std::string> removidos;
    std::istringstream linhas(lista.saida);
    for (std::string nome; std::getline(linhas, nome);) {
        if (nucleo::nomeLaboratorioValido(nome) && rodar(executor, argumentosRemover(nome), prazoCurto).sucesso()) {
            removidos.push_back(nome);
        }
    }
    return removidos;
}

bool imagemExiste(nucleo::ExecutorDeProcessos& executor, const std::string& tag) {
    return simOuNao("verificar imagem", rodar(executor, argumentosImagemExiste(tag), prazoCurto));
}

void construirImagem(nucleo::ExecutorDeProcessos& executor, const std::string& tag, const std::string& contexto) {
    const nucleo::ResultadoProcesso resultado = rodar(executor, argumentosConstruirImagem(tag, contexto), prazoBuild, {},
                                                         64 * 1024 * 1024);
    if (!resultado.sucesso()) {
        falhar("construir imagem", resultado);
    }
}

} // namespace th::laboratorio
