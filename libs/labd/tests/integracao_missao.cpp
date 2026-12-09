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

th::missao::Manifesto manifesto(const std::string& nome = "permission-gate") {
    std::ifstream entrada(std::filesystem::path(TH_PASTA_MISSOES) / (nome + ".json"));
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

// O jogador digitando uma linha de shell no terminal.
int shell(LaboratorioPodman& lab, const std::string& linha) {
    return lab.executar({"penguin", {"bash", "-c", linha}, {}, 30s}).codigo;
}

// Uma missão das que vêm antes da porta: começa aberta, o jeito errado não passa, e soluções
// diferentes passam.
struct Caso {
    std::string nome;
    std::vector<std::string> erradas;               // cada uma sozinha, a partir do início
    std::vector<std::vector<std::string>> solucoes; // cada uma, a partir do início, completa
};

void missaoDaCampanha(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais, const Caso& caso) {
    const th::missao::Manifesto m = manifesto(caso.nome);
    conferir(m.validavel() && m.dicas.size() >= 3, caso.nome + ": validável e com dicas");
    LaboratorioPodman lab(executor, terminais, {m.laboratorio, imagem, {}, m.host});
    lab.remover();
    lab.criar();
    try {
        th::missao::preparar(lab, m);
        conferir(!completa(lab, m), caso.nome + ": começa aberta");
        for (const std::string& errada : caso.erradas) {
            shell(lab, errada);
            conferir(!completa(lab, m), caso.nome + ": não passa com " + errada);
            recomecar(lab, m);
        }
        for (const auto& solucao : caso.solucoes) {
            for (const std::string& linha : solucao) {
                conferir(shell(lab, linha) == 0, caso.nome + ": o comando funciona: " + linha);
            }
            const auto r = th::missao::validar(lab, m);
            conferir(r.completa, caso.nome + ": completa com " + solucao.back());
            recomecar(lab, m);
        }
    } catch (...) {
        lab.remover();
        throw;
    }
    lab.remover();
}

void campanha(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    missaoDaCampanha(executor, terminais, {"who-am-i",
        {"echo root > ~/identidade.txt; id -u > ~/uid.txt; echo aurora > ~/resposta.txt",
         "whoami > ~/identidade.txt; echo 0 > ~/uid.txt; echo aurora > ~/resposta.txt",
         "echo aurora > ~/bem-vindo.txt; whoami > ~/identidade.txt; id -u > ~/uid.txt"},
        {{"whoami > ~/identidade.txt", "id -u > ~/uid.txt", "echo aurora > ~/resposta.txt"},
         {"printf penguin > ~/identidade.txt", "echo 1000 > ~/uid.txt", "echo AURORA > ~/resposta.txt"},
         {"cat bem-vindo.txt", "echo aurora > resposta.txt", "echo ' Penguin ' > identidade.txt", "id > uid.txt"}}});
    missaoDaCampanha(executor, terminais, {"forgotten-manual",
        {"cat ~/arquivo/LEIA-ME.txt > ~/codigo.txt; wc -l < /srv/biblioteca/registro.log > ~/linhas.txt; sort ~/nomes.txt > ~/ordenados.txt",
         "cat ~/arquivo/.codigo-secreto > ~/codigo.txt; echo 36 > ~/linhas.txt; sort ~/nomes.txt > ~/ordenados.txt",
         "cat ~/arquivo/.codigo-secreto > ~/codigo.txt; wc -l < /srv/biblioteca/registro.log > ~/linhas.txt; cp ~/nomes.txt ~/ordenados.txt"},
        {{"cat ~/arquivo/.codigo-secreto > ~/codigo.txt", "wc -l < /srv/biblioteca/registro.log > ~/linhas.txt",
          "sort ~/nomes.txt > ~/ordenados.txt"},
         {"cp ~/arquivo/.codigo-secreto ~/codigo.txt", "wc -l /srv/biblioteca/registro.log > ~/linhas.txt",
          "sort -o ~/ordenados.txt ~/nomes.txt"}}});
    missaoDaCampanha(executor, terminais, {"home-for-everything",
        {"mkdir -p ~/organizado/fotos ~/organizado/notas && cp ~/bagunca/*.png ~/organizado/fotos/ && cp ~/bagunca/*.txt ~/organizado/notas/ && rm ~/bagunca/*.tmp",
         "mkdir -p ~/organizado/fotos ~/organizado/notas && mv ~/bagunca/*.png ~/organizado/fotos/ && mv ~/bagunca/*.txt ~/organizado/notas/",
         "rm -r ~/bagunca && mkdir -p ~/organizado/fotos ~/organizado/notas"},
        {{"mkdir -p ~/organizado/fotos ~/organizado/notas", "mv ~/bagunca/*.png ~/organizado/fotos/",
          "mv ~/bagunca/*.txt ~/organizado/notas/", "rm ~/bagunca/*.tmp"},
         {"mkdir ~/organizado", "cd ~/organizado && mkdir fotos notas",
          "find ~/bagunca -name '*.png' -exec mv {} ~/organizado/fotos/ \\;",
          "mv ~/bagunca/nota-* ~/organizado/notas/ && find ~ -name '*.tmp' -delete"}}});
    const std::string mapa = "cp -r ~/estacao/mapas /srv/backup/; ";
    const std::string diario = "cp ~/estacao/diario/2026-12-08.txt /srv/backup/diario.txt; ";
    const std::string farol = "echo /home/penguin/estacao/mapas/costa/sul > ~/caminho.txt";
    missaoDaCampanha(executor, terminais, {"before-the-storm",
        {"mv ~/estacao/mapas /srv/backup/; mv ~/estacao/diario/2026-12-08.txt /srv/backup/diario.txt; " + farol,
         "mkdir /srv/backup/mapas; cp ~/estacao/mapas/* /srv/backup/mapas/; " + diario + farol,
         mapa + "cp ~/estacao/diario/2026-12-06.txt /srv/backup/diario.txt; " + farol,
         mapa + diario + "echo estacao/mapas/costa/sul > ~/caminho.txt",
         mapa + diario + "echo /home/penguin/estacao/mapas/costa > ~/caminho.txt"},
        {{"cp -r ~/estacao/mapas /srv/backup/", "cp ~/estacao/diario/2026-12-08.txt /srv/backup/diario.txt",
          "cd ~/estacao/mapas/costa/sul && pwd > ~/caminho.txt"},
         {"cd /srv/backup && cp -R ~/estacao/mapas .", "cd ~/estacao/diario && cp 2026-12-08.txt /srv/backup/diario.txt",
          "cd ~/estacao/mapas/costa/sul && cd .. && cd sul && echo \"$PWD/\" > ~/caminho.txt"},
         {"cp -a /home/penguin/estacao/mapas /srv/backup", "cp -r ~/estacao/mapas /srv/backup/",
          "cd ~/estacao && cp diario/$(ls diario | tail -1) /srv/backup/diario.txt",
          "dirname $(find ~ -name farol.txt) > ~/caminho.txt"}}});
    const std::string reg = "/srv/radio/registro.log";
    const std::string certo = "grep ERRO " + reg + " > ~/erros.log; grep -c ERRO " + reg + " > ~/total.txt; echo norte > ~/antena.txt; ";
    missaoDaCampanha(executor, terminais, {"silent-radio",
        {"grep -i erro " + reg + " > ~/erros.log; grep -ic erro " + reg + " > ~/total.txt; echo norte > ~/antena.txt; sed -i 's/142.80/147.30/' ~/radio/radio.conf",
         certo + "echo frequencia=147.30 > ~/radio/radio.conf",
         certo + "sed -i 's/142.80/147.30/' ~/radio/radio.conf; echo leste > ~/antena.txt",
         certo + "echo 'potencia=alta' >> ~/radio/radio.conf; sed -i 's/142.80/147.30/' ~/radio/radio.conf"},
        {{"grep ERRO " + reg + " > ~/erros.log", "grep -c ERRO " + reg + " > ~/total.txt", "echo norte > ~/antena.txt",
          "sed -i 's/142.80/147.30/' ~/radio/radio.conf"},
         {"grep ' ERRO ' " + reg + " | tee ~/erros.log | wc -l > ~/total.txt",
          "grep -o 'antena [a-z]*' ~/erros.log | sort | uniq -c | sort -rn | head -1 | awk '{print $3}' > ~/antena.txt",
          "sed -i 's/^frequencia=.*/frequencia=147.30/' ~/radio/radio.conf"},
         {"cd /srv/radio && grep ERRO registro.log > ~/erros.log && wc -l < ~/erros.log > ~/total.txt",
          "echo Norte > ~/antena.txt", "cd ~/radio && sed -i 's/=142\\.80$/=147.30/' radio.conf"}}});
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
        campanha(executor, terminais);
    } catch (const std::exception& erro) {
        std::cerr << "erro: " << erro.what() << '\n';
        return EXIT_FAILURE;
    }
    return th::teste::encerrar("integracao_missao");
}
