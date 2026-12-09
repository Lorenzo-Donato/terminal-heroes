// Testes adversariais da Permission Gate contra Podman real (ADR 0006: semântica de permissões se
// testa em Linux de verdade, nunca com mocks). Prepara o laboratório pelo manifesto e confere que
// soluções diferentes passam (grupo, ACL) e que permissão demais não passa (chmod 777, 644, 660).
// Sai com 77 (ignorado) sem Podman rootless; o CI exige rootless em integracao_podman.
#include "laboratorio/laboratorio_podman.hpp"
#include "missao/manifesto.hpp"
#include "missao/validador.hpp"
#include "processo/executor_posix.hpp"
#include "processo/pty_posix.hpp"
#include "verificacao.hpp"

#include <chrono>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <sstream>
#include <string>
#include <unistd.h>

#ifndef TH_PASTA_MISSOES
#error "TH_PASTA_MISSOES precisa apontar para content/missions"
#endif

namespace {

using namespace std::chrono_literals;
using th::laboratorio::LaboratorioPodman;
using th::teste::conferir;

const std::string imagem{th::laboratorio::imagemPadrao};
const std::string arquivo = "/srv/oficina/porta.conf";

th::missao::Manifesto manifesto() {
    std::ifstream entrada(std::filesystem::path(TH_PASTA_MISSOES) / "permission-gate.json");
    std::stringstream conteudo;
    conteudo << entrada.rdbuf();
    th::missao::Manifesto m = th::missao::lerManifesto(conteudo.str());
    m.laboratorio = "th-missao-" + std::to_string(::getpid()); // não mexe no laboratório do jogo
    return m;
}

// O jogador digitando no terminal: um comando como penguin.
int jogador(LaboratorioPodman& lab, std::vector<std::string> comando) {
    return lab.executar({"penguin", std::move(comando), {}, 30s}).codigo;
}

bool completa(LaboratorioPodman& lab, const th::missao::Manifesto& m) {
    return th::missao::validar(lab, m).completa;
}

void recomecar(LaboratorioPodman& lab, const th::missao::Manifesto& m) {
    lab.reiniciar();
    th::missao::preparar(lab, m);
}

void estadoInicial(LaboratorioPodman& lab, const th::missao::Manifesto& m) {
    const auto r = th::missao::validar(lab, m);
    conferir(r.objetivos.size() == 4 && !r.objetivos[0] && r.objetivos[1] && !r.completa,
             "início: a porta não lê, o visitante também não, missão aberta");
    conferir(jogador(lab, {"test", "-r", "/home/penguin/oficina/LEIA-ME.txt"}) == 0, "atalho e LEIA-ME no lugar");
    conferir(jogador(lab, {"id", "-nG"}) == 0, "penguin roda id");
}

void permissaoDemais(LaboratorioPodman& lab, const th::missao::Manifesto& m) {
    jogador(lab, {"chmod", "777", arquivo});
    conferir(!completa(lab, m), "chmod 777 não passa");
    jogador(lab, {"chmod", "644", arquivo});
    const auto r = th::missao::validar(lab, m);
    conferir(r.objetivos[0] && !r.objetivos[1] && !r.completa, "chmod 644: a porta lê, mas o visitante também");
    jogador(lab, {"chgrp", "oficina", arquivo});
    jogador(lab, {"chmod", "660", arquivo});
    conferir(!completa(lab, m), "chmod 660 com o grupo: a porta poderia alterar, não passa");
}

void solucaoPorGrupo(LaboratorioPodman& lab, const th::missao::Manifesto& m) {
    recomecar(lab, m);
    conferir(jogador(lab, {"chgrp", "oficina", arquivo}) == 0, "penguin é da oficina e troca o grupo");
    conferir(jogador(lab, {"chmod", "u=rw,g=r,o=", arquivo}) == 0, "chmod simbólico");
    conferir(completa(lab, m), "grupo oficina e 640: missão completa");
}

void solucaoPorAcl(LaboratorioPodman& lab, const th::missao::Manifesto& m) {
    if (jogador(lab, {"sh", "-c", "command -v setfacl"}) != 0) {
        // A imagem oficial traz o pacote acl; uma imagem local de desenvolvimento pode não trazer.
        const char* ci = std::getenv("TH_EXIGIR_ROOTLESS");
        conferir(ci == nullptr || std::string(ci) != "1", "a imagem do CI precisa do setfacl");
        std::cout << "setfacl ausente nesta imagem: solução por ACL não conferida\n";
        return;
    }
    recomecar(lab, m);
    conferir(jogador(lab, {"setfacl", "-m", "u:porta:r", arquivo}) == 0, "setfacl para o usuário porta");
    conferir(completa(lab, m), "ACL só para a porta: outra solução válida também passa");
}

void conteudoAlterado(LaboratorioPodman& lab, const th::missao::Manifesto& m) {
    recomecar(lab, m);
    jogador(lab, {"chgrp", "oficina", arquivo});
    jogador(lab, {"chmod", "640", arquivo});
    lab.executar({"penguin", {"tee", "-a", arquivo}, "abrir_para=todos\n", 30s});
    conferir(!completa(lab, m), "mexer no conteúdo da configuração não passa");
    recomecar(lab, m);
    conferir(!completa(lab, m), "reiniciar volta ao estado inicial");
}

void cenario(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    if (!th::laboratorio::imagemExiste(executor, imagem)) {
        std::cout << "construindo " << imagem << " (só na primeira vez)\n";
        th::laboratorio::construirImagem(executor, imagem, TH_CONTEXTO_IMAGEM);
    }
    const th::missao::Manifesto m = manifesto();
    LaboratorioPodman lab(executor, terminais, {m.laboratorio, imagem, {}, m.host});
    lab.remover();
    lab.criar();
    try {
        th::missao::preparar(lab, m);
        estadoInicial(lab, m);
        permissaoDemais(lab, m);
        solucaoPorGrupo(lab, m);
        solucaoPorAcl(lab, m);
        conteudoAlterado(lab, m);
    } catch (...) {
        lab.remover();
        throw;
    }
    lab.remover();
}

} // namespace

int main() {
    th::processo::ExecutorPosix executor;
    th::nucleo::PedidoProcesso pedido;
    pedido.argumentos = th::laboratorio::argumentosAmbiente();
    pedido.prazo = 30s;
    const auto ambiente = executor.executar(pedido);
    if (!ambiente.sucesso() || !th::laboratorio::rootlessConfirmado(ambiente.saida)) {
        std::cout << "sem Podman rootless: teste ignorado (integracao_podman confere a recusa)\n";
        return th::teste::ignorado;
    }
    try {
        th::processo::AbridorPty terminais;
        cenario(executor, terminais);
    } catch (const std::exception& erro) {
        std::cerr << "erro: " << erro.what() << '\n';
        return EXIT_FAILURE;
    }
    return th::teste::encerrar("integracao_missao");
}
