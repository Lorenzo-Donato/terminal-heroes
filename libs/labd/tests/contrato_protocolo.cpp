#include "protocolo/mensagens.hpp"
#include "verificacao.hpp"

#include <fstream>
#include <string>
#include <string_view>

namespace {
using namespace th;
using namespace th::protocolo;
using th::teste::conferir;

constexpr std::uint32_t sessao = 7;
constexpr std::string_view missao = "silent-radio";

Pedido proximo(std::istream& entrada, TipoPedido tipo, const char* nome) {
    std::string linha;
    if (!std::getline(entrada, linha)) {
        throw std::runtime_error(std::string("faltou o pedido Godot: ") + nome);
    }
    auto pedido = interpretarPedido(linha);
    conferir(pedido.tipo == tipo, std::string("tipo do pedido ") + nome);
    return pedido;
}

void conferirConexao(std::istream& entrada) {
    conferir(proximo(entrada, TipoPedido::Ola, "ola").versao == versaoProtocolo, "versão do protocolo");
    const auto abrir = proximo(entrada, TipoPedido::AbrirSessao, "abrir_sessao");
    conferir(abrir.missao == missao && abrir.tamanho == nucleo::TamanhoTerminal{80, 24} &&
                 abrir.terminal == "pc-edicao", "missão, tamanho e terminal da sessão");
    const auto validar = proximo(entrada, TipoPedido::Validar, "validar");
    conferir(validar.missao == missao && validar.sessao == sessao, "missão e sessão a validar");
    conferir(proximo(entrada, TipoPedido::Reiniciar, "reiniciar").missao == missao, "missão a reiniciar");
}

void conferirEntrada(std::istream& entrada) {
    const auto tecla = proximo(entrada, TipoPedido::Teclar, "teclar Ctrl+C");
    conferir(tecla.sessao == sessao && tecla.tecla == "c" && tecla.modificadores.ctrl, "tecla e modificador");
    const auto texto = proximo(entrada, TipoPedido::Teclar, "teclar texto");
    conferir(texto.sessao == sessao && texto.texto == "ç", "texto UTF-8 digitado");
    const auto colar = proximo(entrada, TipoPedido::Colar, "colar");
    conferir(colar.sessao == sessao && colar.texto == "uma linha\noutra ação", "colar com quebra de linha e UTF-8");
    const auto tamanho = proximo(entrada, TipoPedido::Redimensionar, "redimensionar");
    conferir(tamanho.sessao == sessao && tamanho.tamanho == nucleo::TamanhoTerminal{100, 30}, "redimensionamento");
}

void conferirHistorico(std::istream& entrada) {
    const auto rolar = proximo(entrada, TipoPedido::Rolar, "rolar");
    conferir(rolar.sessao == sessao && rolar.linhas == -maximoRolagem && !rolar.fim, "rolagem limitada");
    const auto fim = proximo(entrada, TipoPedido::Rolar, "rolar ao fim");
    conferir(fim.sessao == sessao && fim.fim, "rolagem ao fim");
    const auto busca = proximo(entrada, TipoPedido::Buscar, "buscar");
    conferir(busca.sessao == sessao && busca.texto == "ação" && !busca.paraCima, "busca para baixo");
    const auto trecho = proximo(entrada, TipoPedido::Trecho, "trecho");
    conferir(trecho.sessao == sessao && trecho.de == 0 && trecho.ate == 10, "intervalo do histórico");
    conferir(proximo(entrada, TipoPedido::Ocultar, "ocultar").sessao == sessao, "ocultar sessão");
    conferir(proximo(entrada, TipoPedido::Mostrar, "mostrar").sessao == sessao, "mostrar sessão");
    conferir(proximo(entrada, TipoPedido::Fechar, "fechar").sessao == sessao, "fechar sessão");
    (void)proximo(entrada, TipoPedido::Encerrar, "encerrar");
}

void escreverRespostas(std::ostream& saida) {
    const nucleo::Grade grade{{2, 3}, {{{"é", 1, 0, {}, {}}, {}}, {{}, {}}, {{}, {}}}, {1, 0, true}, {3, 0, 3}};
    nucleo::Grade gradeDelta = grade;
    gradeDelta.linhas[2][0] = {"!", 1, 0, {}, {}};
    gradeDelta.cursor = {1, 2, true};
    saida << mensagemOla("contrato") << '\n'
          << mensagemSessaoAberta(sessao, {"radio", "O rádio", {"Conferir"}, true, {"Dica"}, "pc-edicao", "penguin", "Edição"},
                                  {80, 24}, missao) << '\n'
          << mensagemGrade(sessao, 3, grade) << '\n'
          << mensagemGradeIncremental(sessao, 4, gradeDelta, grade) << '\n'
          << mensagemValidacao(missao, {{true, false}, false, {true, false}, {{"portadora", true}}}, sessao, 11) << '\n'
          << mensagemBusca(sessao, "ação", {4, 2, 4, 1, 2}) << '\n'
          << mensagemTrecho(sessao, 4, {"ação", "sinal ativo"}) << '\n'
          << mensagemSessaoEncerrada(sessao, 3) << '\n'
          << mensagemMissaoReiniciada(missao) << '\n'
          << mensagemErro("sessão indisponível") << '\n';
}
} // namespace

int main(int argc, char** argv) {
    if (argc != 3) {
        std::cerr << "uso: teste_contrato_protocolo <pedidos> <respostas>\n";
        return 1;
    }
    try {
        std::ifstream entrada(argv[1]);
        conferirConexao(entrada);
        conferirEntrada(entrada);
        conferirHistorico(entrada);
        std::string extra;
        conferir(entrada.eof() || !std::getline(entrada, extra), "nenhum pedido extra");
        std::ofstream saida(argv[2]);
        escreverRespostas(saida);
        saida.close();
        conferir(bool(saida), "gravar respostas do labd");
    } catch (const std::exception& erro) {
        conferir(false, erro.what());
    }
    return th::teste::encerrar("contrato Godot/labd");
}
