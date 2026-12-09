#include "app/cli.hpp"
#include "app/diagnostico.hpp"
#include "laboratorio/laboratorio_podman.hpp"
#include "processo/executor_posix.hpp"
#include "processo/pty_posix.hpp"
#include "processo/terminal_local.hpp"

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

// Adaptadores reais, montados uma vez e injetados no domínio (ADR 0007).
struct Adaptadores {
    processo::ExecutorPosix executor;
    processo::AbridorPty terminais;
};

laboratorio::LaboratorioPodman abrirLab(Adaptadores& a, const std::string& nome) {
    return {a.executor, a.terminais,
            {nome, std::string(laboratorio::imagemPadrao), {}, std::string(laboratorio::hostPadrao)}};
}

int executarNoLab(Adaptadores& a, const app::Comando& comando) {
    auto lab = abrirLab(a, comando.nome);
    const nucleo::ResultadoProcesso resultado = lab.executar({comando.usuario, comando.comando, {}, std::chrono::seconds(60)});
    std::cout << resultado.saida;
    std::cerr << resultado.erro;
    if (resultado.estourouPrazo) {
        std::cerr << "labd: prazo esgotado\n";
    }
    return resultado.codigo;
}

int sessao(Adaptadores& a, const app::Comando& comando) {
    auto lab = abrirLab(a, comando.nome);
    auto canal = lab.abrirSessao(comando.usuario, processo::tamanhoTerminalLocal().value_or(nucleo::TamanhoTerminal{}));
    return processo::conectarTerminalLocal(*canal);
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

int executarLab(Adaptadores& a, const app::Comando& comando) {
    using app::Acao;
    switch (comando.acao) {
    case Acao::ImagemConstruir:
        return construir(a.executor, comando.contexto);
    case Acao::LabExecutar:
        return executarNoLab(a, comando);
    case Acao::LabSessao:
        return sessao(a, comando);
    case Acao::LabLimpar:
        return limpar(a.executor);
    case Acao::LabCriar:
        abrirLab(a, comando.nome).criar();
        break;
    case Acao::LabReiniciar:
        abrirLab(a, comando.nome).reiniciar();
        break;
    default:
        abrirLab(a, comando.nome).remover();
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
        Adaptadores adaptadores;
        return executarLab(adaptadores, comando);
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
