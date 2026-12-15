#include "app/cli.hpp"
#include "app/diagnostico.hpp"
#include "app/missoes.hpp"
#include "laboratorio/laboratorio_podman.hpp"
#include "processo/ambiente.hpp"
#include "processo/executor_posix.hpp"
#include "processo/checkpoints.hpp"
#include "processo/linhas_stdio.hpp"
#include "processo/pty_posix.hpp"
#include "processo/terminal_local.hpp"
#include "processo/trava_campanha.hpp"
#include "protocolo/mensagens.hpp"
#include "protocolo/servidor.hpp"
#ifdef TH_COM_GHOSTTY
#include "vt/emulador_ghostty.hpp"
#endif

#include <chrono>
#include <csignal>
#include <cstdlib>
#include <unistd.h>
#include <filesystem>
#include <iostream>
#include <stdexcept>
#include <string>
#include <thread>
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

#ifdef TH_COM_GHOSTTY
// Ao abrir o jogo: laboratórios do jogo que não pertencem a nenhuma missão atual (de versões antigas,
// de testes interrompidos) são removidos. Os das missões ficam, com o que o jogador fez neles. Sem
// Podman utilizável, só avisa: o erro aparece de novo, com contexto, quando a missão abrir.
void limparLaboratoriosSemMissao(nucleo::ExecutorDeProcessos& executor) {
    try {
        std::vector<std::string> daMissao;
        for (const auto& [nome, manifesto] : app::missoesConhecidas()) {
            daMissao.push_back(manifesto.laboratorio);
        }
        for (const std::string& nome : laboratorio::limparOrfaos(executor, daMissao)) {
            std::cerr << "labd: laboratório órfão removido: " << nome << '\n';
        }
    } catch (const std::exception& e) {
        std::cerr << "labd: limpeza de órfãos não rodou: " << e.what() << '\n';
    }
}

void atenderCampanha(app::SessoesDeMissao& missoes) {
    using namespace std::chrono_literals;
    protocolo::Servidor servidor(missoes, TH_VERSAO);
    processo::LeitorDeLinhas entrada(STDIN_FILENO, protocolo::maximoLinha);
    const auto emitir = [](const std::vector<std::string>& mensagens) {
        for (const std::string& m : mensagens) {
            processo::escreverLinha(STDOUT_FILENO, m);
        }
    };
    auto proximoSalvamento = std::chrono::steady_clock::now();
    for (;;) {
        const auto linhas = entrada.ler(servidor.sessoes() > 0 || servidor.validando() ? 1ms : 100ms);
        if (!linhas) { return; }
        for (const std::string& linha : *linhas) {
            emitir(servidor.receber(linha));
            if (servidor.encerrando()) { return; }
        }
        emitir(servidor.bombear(15ms));
        const auto agora = std::chrono::steady_clock::now();
        if (agora >= proximoSalvamento) {
            proximoSalvamento = agora + 250ms;
            if (const auto erro = missoes.salvarAutomaticamente()) {
                processo::escreverLinha(STDOUT_FILENO, protocolo::mensagemFalhaAutosave(*erro));
            }
        }
    }
}
#endif

// Protocolo local por stdin/stdout (a Godot inicia o labd como filho). stdout é só do protocolo;
// diagnósticos vão para stderr. Termina quando o stdin fecha.
int servir(Adaptadores& a, const app::Comando& comando) {
#ifdef TH_COM_GHOSTTY
    // O frontend pode fechar os dois lados do pipe. Ainda precisamos processar o EOF e guardar o trabalho.
    std::signal(SIGPIPE, SIG_IGN);
    processo::TravaCampanha trava(comando.campanha);
    app::SessoesDeMissao missoes(a.executor, a.terminais, [&comando](nucleo::TamanhoTerminal t) {
        return std::make_unique<vt::EmuladorGhostty>(t, comando.historico);
    }, comando.campanha);
    // A manutenção só toca laboratórios fora da campanha. O handshake e a sessão podem abrir em paralelo.
    const std::jthread limpeza([&a] { limparLaboratoriosSemMissao(a.executor); });
    atenderCampanha(missoes);
    if (!missoes.salvarAntesDeSair()) {
        std::cerr << "labd: falha ao guardar trabalho pendente / could not save pending work\n";
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
#else
    (void)a;
    (void)comando;
    std::cerr << "labd: compilado sem o emulador de terminal (TH_GHOSTTY=OFF); servir indisponível\n";
    return EXIT_FAILURE;
#endif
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
    case Acao::CampanhaSalvar: {
        processo::TravaCampanha trava(comando.campanha);
        app::SessoesDeMissao missoes(a.executor, a.terminais, {}, comando.campanha);
        missoes.salvarCheckpoint(comando.nome);
        std::cout << "checkpoint salvo / checkpoint saved\n";
        return EXIT_SUCCESS;
    }
    case Acao::CampanhaRemover: {
        processo::TravaCampanha trava(comando.campanha);
        for (const auto& nome : laboratorio::removerCampanha(a.executor, a.terminais, comando.campanha)) {
            std::cout << "removido / removed: " << nome << '\n';
        }
        processo::apagarCheckpointsDaCampanha(comando.campanha);
        return EXIT_SUCCESS;
    }
    case Acao::ImagemConstruir:
        return construir(a.executor, comando.contexto);
    case Acao::LabExecutar:
        return executarNoLab(a, comando);
    case Acao::LabSessao:
        return sessao(a, comando);
    case Acao::Servir:
        return servir(a, comando);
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
    th::processo::limparPathDoWindows(); // antes de qualquer thread ou podman: ver ambiente.hpp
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
