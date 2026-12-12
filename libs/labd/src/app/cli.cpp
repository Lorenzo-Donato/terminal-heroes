#include "app/cli.hpp"
#include "nucleo/identificadores.hpp"

#include <exception>
#include <stdexcept>

namespace th::app {
namespace {

using Args = std::vector<std::string>;

void exigirQuantidade(const Args& args, std::size_t quantidade, const char* uso) {
    if (args.size() != quantidade) {
        throw std::invalid_argument(std::string("uso: ") + uso);
    }
}

Comando interpretarImagem(const Args& args) {
    if (args.size() == 3 && args[1] == "construir") {
        return {Acao::ImagemConstruir, {}, {}, {}, args[2]};
    }
    throw std::invalid_argument("uso: labd imagem construir <diretório>");
}

Comando interpretarExecutar(const Args& args) {
    // lab executar <nome> <usuario> -- <comando...>
    if (args.size() < 6 || args[4] != "--") {
        throw std::invalid_argument("uso: labd lab executar <nome> <usuário> -- <comando> [argumentos...]");
    }
    return {Acao::LabExecutar, args[2], args[3], Args(args.begin() + 5, args.end()), {}};
}

Comando interpretarLab(const Args& args) {
    const std::string sub = args.size() > 1 ? args[1] : "";
    if (sub == "executar") {
        return interpretarExecutar(args);
    }
    if (sub == "sessao") {
        exigirQuantidade(args, 4, "labd lab sessao <nome> <usuário>");
        return {Acao::LabSessao, args[2], args[3], {}, {}};
    }
    if (sub == "limpar") {
        exigirQuantidade(args, 2, "labd lab limpar");
        return {Acao::LabLimpar, {}, {}, {}, {}};
    }
    const Acao acao = sub == "criar" ? Acao::LabCriar
                    : sub == "reiniciar" ? Acao::LabReiniciar
                    : sub == "remover" ? Acao::LabRemover
                                       : Acao::Ajuda;
    if (acao == Acao::Ajuda) {
        throw std::invalid_argument("subcomando desconhecido: lab " + sub);
    }
    exigirQuantidade(args, 3, "labd lab criar|reiniciar|remover <nome>");
    return {acao, args[2], {}, {}, {}};
}

// labd servir [--historico N]
Comando interpretarServir(const Args& argumentos) {
    Comando c{Acao::Servir, {}, {}, {}, {}};
    if (argumentos.size() == 1) {
        return c;
    }
    if (argumentos.size() >= 3 && argumentos[1] == "--campanha") {
        if (!nucleo::campanhaValida(argumentos[2])) {
            throw std::invalid_argument("campanha inválida / invalid campaign ID");
        }
        Args restantes{"servir"};
        restantes.insert(restantes.end(), argumentos.begin() + 3, argumentos.end());
        if (restantes.size() > 1 && restantes[1] == "--campanha") {
            throw std::invalid_argument("campanha duplicada / duplicate campaign ID");
        }
        c = interpretarServir(restantes);
        c.campanha = argumentos[2];
        return c;
    }
    if (argumentos.size() != 3 || argumentos[1] != "--historico") {
        throw std::invalid_argument("uso: labd servir [--campanha ID] [--historico N]");
    }
    std::size_t lido = 0;
    std::size_t usado = 0;
    try {
        lido = std::stoul(argumentos[2], &usado);
    } catch (const std::exception&) {
        usado = 0;
    }
    if (usado == 0 || usado != argumentos[2].size() || lido < historicoMinimo || lido > historicoMaximo) {
        throw std::invalid_argument("--historico precisa de um número entre 1000 e 100000");
    }
    c.historico = lido;
    return c;
}

Comando interpretarCampanha(const Args& argumentos) {
    const bool salvar = argumentos.size() > 1 && argumentos[1] == "salvar";
    exigirQuantidade(argumentos, salvar ? 4 : 3, "labd campanha remover ID | campanha salvar ID MISSAO");
    if ((!salvar && argumentos[1] != "remover") || !nucleo::campanhaValida(argumentos[2])) {
        throw std::invalid_argument("campanha inválida / invalid campaign ID");
    }
    Comando c;
    c.acao = salvar ? Acao::CampanhaSalvar : Acao::CampanhaRemover;
    c.campanha = argumentos[2];
    if (salvar) { c.nome = argumentos[3]; }
    return c;
}

} // namespace

Comando interpretar(const Args& argumentos) {
    const std::string primeiro = argumentos.empty() ? "--ajuda" : argumentos.front();
    if (primeiro == "--ajuda" || primeiro == "ajuda") {
        return {};
    }
    if (primeiro == "--versao") {
        return {Acao::Versao, {}, {}, {}, {}};
    }
    if (primeiro == "--diagnostico") {
        return {Acao::Diagnostico, {}, {}, {}, {}};
    }
    if (primeiro == "servir") {
        return interpretarServir(argumentos);
    }
    if (primeiro == "campanha") {
        return interpretarCampanha(argumentos);
    }
    if (primeiro == "imagem") {
        return interpretarImagem(argumentos);
    }
    if (primeiro == "lab") {
        return interpretarLab(argumentos);
    }
    throw std::invalid_argument("opção desconhecida: " + primeiro);
}

const char* textoDeUso() noexcept {
    return "uso:\n"
           "  labd --versao | --diagnostico | --ajuda\n"
           "  labd servir [--campanha ID] [--historico N]\n"
           "  labd campanha remover ID            (descarte explícito; recusa campanha em uso)\n"
           "  labd campanha salvar ID MISSAO      (checkpoint; recusa campanha em uso)\n"
           "  labd imagem construir <diretório>\n"
           "  labd lab criar <nome>\n"
           "  labd lab executar <nome> <usuário> -- <comando> [argumentos...]\n"
           "  labd lab sessao <nome> <usuário>      (terminal interativo; saia com exit)\n"
           "  labd lab reiniciar <nome>\n"
           "  labd lab remover <nome>\n"
           "  labd lab limpar\n"
           "Nomes de laboratório começam com \"th-\" (ex.: th-permission-gate).\n";
}

} // namespace th::app
