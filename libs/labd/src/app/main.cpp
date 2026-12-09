#include "app/cli.hpp"
#include "app/diagnostico.hpp"
#include "laboratorio/laboratorio_podman.hpp"
#include "processo/executor_posix.hpp"

#include <cstdlib>
#include <filesystem>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

#ifndef TH_VERSAO
#define TH_VERSAO "0.0.0"
#endif

namespace {

using namespace th;

laboratorio::LaboratorioPodman abrirLab(nucleo::ExecutorDeProcessos& executor, const std::string& nome) {
    return {executor, {nome, std::string(laboratorio::imagemPadrao), {}}};
}

int executarNoLab(nucleo::ExecutorDeProcessos& executor, const app::Comando& comando) {
    auto lab = abrirLab(executor, comando.nome);
    const nucleo::ResultadoProcesso resultado = lab.executar({comando.usuario, comando.comando, {}, std::chrono::seconds(60)});
    std::cout << resultado.saida;
    std::cerr << resultado.erro;
    if (resultado.estourouPrazo) {
        std::cerr << "labd: prazo esgotado\n";
    }
    return resultado.codigo;
}

int construir(nucleo::ExecutorDeProcessos& executor, const std::string& contexto) {
    const std::string absoluto = std::filesystem::canonical(contexto).string();
    laboratorio::construirImagem(executor, std::string(laboratorio::imagemPadrao), absoluto);
    std::cout << "imagem " << laboratorio::imagemPadrao << " construída\n";
    return EXIT_SUCCESS;
}

int limpar(nucleo::ExecutorDeProcessos& executor) {
    for (const std::string& nome : laboratorio::limparOrfaos(executor)) {
        std::cout << "removido " << nome << '\n';
    }
    return EXIT_SUCCESS;
}

int executarLab(nucleo::ExecutorDeProcessos& executor, const app::Comando& comando) {
    using app::Acao;
    switch (comando.acao) {
    case Acao::ImagemConstruir:
        return construir(executor, comando.contexto);
    case Acao::LabExecutar:
        return executarNoLab(executor, comando);
    case Acao::LabLimpar:
        return limpar(executor);
    case Acao::LabCriar:
        abrirLab(executor, comando.nome).criar();
        break;
    case Acao::LabReiniciar:
        abrirLab(executor, comando.nome).reiniciar();
        break;
    default:
        abrirLab(executor, comando.nome).remover();
        break;
    }
    return EXIT_SUCCESS;
}

int despachar(const app::Comando& comando) {
    switch (comando.acao) {
    case app::Acao::Ajuda:
        std::cout << app::textoDeUso();
        return EXIT_SUCCESS;
    case app::Acao::Versao:
        std::cout << "labd " << TH_VERSAO << '\n';
        return EXIT_SUCCESS;
    case app::Acao::Diagnostico:
        app::diagnosticar(std::cout, TH_VERSAO);
        return EXIT_SUCCESS;
    default: {
        processo::ExecutorPosix executor;
        return executarLab(executor, comando);
    }
    }
}

} // namespace

int main(int argc, char** argv) {
    try {
        return despachar(app::interpretar(std::vector<std::string>(argv + 1, argv + argc)));
    } catch (const std::invalid_argument& erro) {
        std::cerr << "labd: " << erro.what() << '\n' << app::textoDeUso();
        return 2;
    } catch (const std::exception& erro) {
        std::cerr << "labd: " << erro.what() << '\n';
        return 1;
    }
}
