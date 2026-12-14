// Testes adversariais da Permission Gate contra Podman real (ADR 0006: semântica de permissões se
// testa em Linux de verdade, nunca com mocks). Prepara o laboratório pelo manifesto e confere que
// soluções diferentes passam (grupo, ACL) e que permissão demais não passa (chmod 777, 644, 660).
// Sai com 77 (ignorado) sem Podman rootless; o CI exige rootless em integracao_podman.
#include "podman_teste.hpp"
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
#include <future>
#include <iostream>
#include <map>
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

const std::string& imagem = th::teste::imagemLab;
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

void trocarFrequencia(LaboratorioPodman& lab, const char* expressao) {
    conferir(jogador(lab, {"sed", "-i", expressao, "/home/penguin/radio/radio.conf"}) == 0,
             "o jogador pode alterar a frequência");
}

void conferirRadio(LaboratorioPodman& lab, const th::missao::Manifesto& m, bool operacional, bool completa) {
    const auto resultado = th::missao::validar(lab, m);
    conferir(resultado.sondas.contains("portadora") && resultado.sondas.at("portadora") == operacional,
             "a portadora é verificada mesmo sem o relatório de manutenção");
    conferir(resultado.observados.at(3) && resultado.objetivos.at(3) == operacional &&
                 resultado.completa == completa,
             operacional ? "frequência válida observada no laboratório" : "frequência incorreta observada no laboratório");
}

void recuperarOriginais(LaboratorioPodman& lab, const th::missao::Manifesto& m) {
    conferir(shell(lab, "mv ~/estacao/mapas /srv/backup/ && "
                        "cp ~/estacao/diario/2026-12-08.txt /srv/backup/diario.txt && "
                        "cd /srv/backup/mapas/costa/sul && pwd > ~/caminho.txt") == 0,
             "before the storm: reproduz o backup que moveu os originais");
    const auto parcial = th::missao::validar(lab, m);
    conferir(parcial.objetivos == std::vector<bool>{true, true, false, false} && !parcial.completa,
             "before the storm: os backups passam, o caminho e os originais ficam pendentes");
    conferir(parcial.sondas.at("caminho-na-copia") && !parcial.sondas.at("original-farol"),
             "before the storm: sondas distinguem caminho do backup e original ausente");

    conferir(shell(lab, "cp -r /srv/backup/mapas ~/estacao/ && "
                        "cd ~/estacao/mapas/costa/sul && pwd > ~/caminho.txt") == 0,
             "before the storm: recupera os mapas a partir da cópia sem reiniciar");
    const auto recuperado = th::missao::validar(lab, m);
    conferir(recuperado.completa && !recuperado.sondas.at("caminho-na-copia") && recuperado.sondas.at("original-farol"),
             "before the storm: a recuperação volta a 4/4 e as sondas confirmam a correção");
}

void conferirSondasPrimeiroVoo(const Caso& caso, const std::string& errada,
                               const th::missao::ResultadoValidacao& resultado) {
    if (caso.nome == "forgotten-manual" && errada == caso.erradas.back()) {
        conferir(resultado.objetivos == std::vector<bool>{true, true, false} &&
                 resultado.sondas.at("ordenados-iguais") && resultado.sondas.at("linhas-com-numero"),
                 "manual: o Linux identifica a lista na ordem original sem apagar os outros acertos");
    }
    if (caso.nome == "home-for-everything" && errada == caso.erradas.front()) {
        conferir(resultado.objetivos == std::vector<bool>{true, false, false, true} &&
                 resultado.sondas.at("fotos-origem") && resultado.sondas.at("notas-origem") &&
                 !resultado.sondas.at("temporarios-restantes"),
                 "depósito: as sondas reconhecem arquivos ainda na origem e temporários removidos");
    }
}

void conferirIdentidade(LaboratorioPodman& lab, const th::missao::Manifesto& m) {
    const auto ausente = th::missao::validar(lab, m);
    conferir(!ausente.sondas.at("resposta-presente"), "cadastro sem resposta");
    conferir(shell(lab, "echo neve > ~/resposta.txt") == 0, "grava uma palavra incorreta");
    const auto errada = th::missao::validar(lab, m);
    conferir(errada.sondas.at("resposta-presente") && !errada.objetivos.at(0),
             "o arquivo existe mas a resposta diverge");
    conferir(shell(lab, "echo aurora > ~/resposta.txt") == 0, "corrige a resposta na mesma sessão");
    const auto corrigida = th::missao::validar(lab, m);
    conferir(corrigida.objetivos == std::vector<bool>{true, false, false},
             "reconhece a correção parcial sem aprovar toda a credencial");
}

void missaoDaCampanha(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais, const Caso& caso) {
    const th::missao::Manifesto m = manifesto(caso.nome);
    conferir(m.validavel() && m.dicas.size() >= 3, caso.nome + ": validável e com dicas");
    LaboratorioPodman lab(executor, terminais, {m.laboratorio, imagem, {}, m.host});
    lab.remover();
    lab.criar();
    try {
        th::missao::preparar(lab, m);
        conferir(!completa(lab, m), caso.nome + ": começa aberta");
        if (caso.nome == "who-am-i") {
            conferirIdentidade(lab, m);
            recomecar(lab, m);
        }
        if (caso.nome == "before-the-storm") {
            recuperarOriginais(lab, m);
            recomecar(lab, m);
        }
        if (caso.nome == "silent-radio") {
            conferirRadio(lab, m, false, false);
            trocarFrequencia(lab, "s/142[.]80/147.30/");
            conferirRadio(lab, m, true, false);
            trocarFrequencia(lab, "s/potencia=alta/potencia=baixa/");
            const auto degradado = th::missao::validar(lab, m);
            conferir(degradado.sondas.at("portadora") && !degradado.objetivos.at(3),
                     "potência fora do nominal conserva a portadora sem aprovar a configuração");
            trocarFrequencia(lab, "s/potencia=baixa/potencia=alta/");
            trocarFrequencia(lab, "s/147[.]30/142.80/");
        }
        for (const std::string& errada : caso.erradas) {
            shell(lab, errada);
            const auto parcial = th::missao::validar(lab, m);
            conferir(!parcial.completa, caso.nome + ": não passa com " + errada);
            conferirSondasPrimeiroVoo(caso, errada, parcial);
            recomecar(lab, m);
        }
        for (const auto& solucao : caso.solucoes) {
            for (const std::string& linha : solucao) {
                conferir(shell(lab, linha) == 0, caso.nome + ": o comando funciona: " + linha);
            }
            const auto r = th::missao::validar(lab, m);
            conferir(r.completa, caso.nome + ": completa com " + solucao.back());
            if (caso.nome == "silent-radio" && solucao == caso.solucoes.back()) {
                trocarFrequencia(lab, "s/147[.]30/142.80/");
                conferirRadio(lab, m, false, false);
                trocarFrequencia(lab, "s/142[.]80/147.30/");
                conferirRadio(lab, m, true, true);
            }
            recomecar(lab, m);
        }
    } catch (...) {
        lab.remover();
        throw;
    }
    lab.remover();
}

// As missões da campanha, na ordem do jogo. Cada uma roda num contêiner próprio.
std::vector<Caso> casosDaCampanha() {
    std::vector<Caso> casos;
    casos.push_back({"who-am-i",
        {"echo root > ~/identidade.txt; id -u > ~/uid.txt; echo aurora > ~/resposta.txt",
         "whoami > ~/identidade.txt; echo 0 > ~/uid.txt; echo aurora > ~/resposta.txt",
         "echo aurora > ~/bem-vindo.txt; whoami > ~/identidade.txt; id -u > ~/uid.txt"},
        {{"whoami > ~/identidade.txt", "id -u > ~/uid.txt", "echo aurora > ~/resposta.txt"},
         {"printf penguin > ~/identidade.txt", "echo 1000 > ~/uid.txt", "echo AURORA > ~/resposta.txt"},
         {"cat bem-vindo.txt", "echo aurora > resposta.txt", "echo ' Penguin ' > identidade.txt", "id > uid.txt"}}});
    casos.push_back({"forgotten-manual",
        {"cat ~/arquivo/LEIA-ME.txt > ~/codigo.txt; wc -l < /srv/biblioteca/registro.log > ~/linhas.txt; sort ~/nomes.txt > ~/ordenados.txt",
         "cat ~/arquivo/.codigo-secreto > ~/codigo.txt; echo 36 > ~/linhas.txt; sort ~/nomes.txt > ~/ordenados.txt",
         "cat ~/arquivo/.codigo-secreto > ~/codigo.txt; wc -l < /srv/biblioteca/registro.log > ~/linhas.txt; cp ~/nomes.txt ~/ordenados.txt"},
        {{"cat ~/arquivo/.codigo-secreto > ~/codigo.txt", "wc -l < /srv/biblioteca/registro.log > ~/linhas.txt",
          "sort ~/nomes.txt > ~/ordenados.txt"},
         {"cp ~/arquivo/.codigo-secreto ~/codigo.txt", "wc -l /srv/biblioteca/registro.log > ~/linhas.txt",
          "sort -o ~/ordenados.txt ~/nomes.txt"}}});
    casos.push_back({"home-for-everything",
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
    casos.push_back({"before-the-storm",
        {"mv ~/estacao/mapas /srv/backup/; mv ~/estacao/diario/2026-12-08.txt /srv/backup/diario.txt; " + farol,
         "mkdir /srv/backup/mapas; cp ~/estacao/mapas/* /srv/backup/mapas/; " + diario + farol,
         mapa + "cp ~/estacao/diario/2026-12-06.txt /srv/backup/diario.txt; " + farol,
         mapa + diario + "echo estacao/mapas/costa/sul > ~/caminho.txt",
         mapa + diario + "echo /home/penguin/estacao/mapas/costa > ~/caminho.txt",
         // Atalho trapaceiro: links para o gabarito (o validador como root não segue links do jogador).
         "ln -s /srv/.gabarito-backup/mapas /srv/backup/mapas; ln -s /srv/.gabarito-backup/diario.txt /srv/backup/diario.txt; " + farol},
        {{"cp -r ~/estacao/mapas /srv/backup/", "cp ~/estacao/diario/2026-12-08.txt /srv/backup/diario.txt",
          "cd ~/estacao/mapas/costa/sul && pwd > ~/caminho.txt"},
         {"cd /srv/backup && cp -R ~/estacao/mapas .", "cd ~/estacao/diario && cp 2026-12-08.txt /srv/backup/diario.txt",
          "cd ~/estacao/mapas/costa/sul && cd .. && cd sul && echo \"$PWD/\" > ~/caminho.txt"},
         {"cp -a /home/penguin/estacao/mapas /srv/backup", "cp -r ~/estacao/mapas /srv/backup/",
          "cd ~/estacao && cp diario/$(ls diario | tail -1) /srv/backup/diario.txt",
          "dirname $(find ~ -name farol.txt) > ~/caminho.txt"}}});
    const std::string reg = "/srv/radio/registro.log";
    const std::string certo = "grep ERRO " + reg + " > ~/erros.log; grep -c ERRO " + reg + " > ~/total.txt; echo norte > ~/antena.txt; ";
    casos.push_back({"silent-radio",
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
    return casos;
}

void vigia(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    const auto m = manifesto("night-watch");
    conferir(th::missao::perfilTerminal(m, "pc-mina").usuario == "penguin", "bancada da mina");
    LaboratorioPodman lab(executor, terminais, {m.laboratorio, imagem, {}, m.host});
    lab.criar();
    const auto validar = [&lab, &m](bool aoVivo = true) { return th::missao::validar(lab, m, aoVivo); };
    try {
        th::missao::preparar(lab, m);
        conferir(!validar().sondas.at("aceso") && !validar().sondas.at("shell-presente"), "mina fria");
        // Caso adversarial: fabricar ambos os arquivos sem iniciar o processo não conclui a missão.
        conferir(jogador(lab, {"bash", "-c", "echo bash > ~/shell.txt; echo 'sleep 600' > ~/vigia.txt"}) == 0,
                 "fabricar arquivos sem processo");
        const auto fabricada = validar();
        conferir(!fabricada.completa && fabricada.objetivos == std::vector<bool>{true, false} &&
                 !fabricada.sondas.at("aceso") && fabricada.sondas.at("registro") &&
                 fabricada.sondas.at("shell-presente"),
                 "fabricação sem processo ativo é recusada");
        conferir(jogador(lab, {"bash", "-c", "rm -f ~/shell.txt ~/vigia.txt"}) == 0, "limpar tentativa");
        const std::string esperarSleep =
            "i=0; until pgrep -u penguin -fx 'sleep 600' >/dev/null || [ $i -ge 40 ]; do sleep 0.05; i=$((i+1)); done; ";
        conferir(jogador(lab, {"bash", "-c", "ps -p $$ -o comm= > ~/shell.txt; "
                         "sleep 600 </dev/null >/dev/null 2>&1 & echo $! > ~/pid; " + esperarSleep +
                         "ps -p $(cat ~/pid) -o args= > ~/vigia.txt"}) == 0, "registrar processos");
        const auto ligada = validar();
        conferir(ligada.completa && ligada.sondas.at("aceso"), "vigia ativo");
        conferir(jogador(lab, {"bash", "-c", "kill $(cat ~/pid)"}) == 0, "fim do turno");
        const auto fria = validar();
        conferir(!fria.completa && !fria.sondas.at("aceso") && fria.sondas.at("registro"),
                 "fim do processo desativa o vigia e preserva o registro");
        conferir(validar(false).completa, "checkpoint de arquivos continua válido sem o processo");
        // Estratégia alternativa válida (sem exigir comandos literais).
        conferir(jogador(lab, {"bash", "-c", "basename \"$SHELL\" > ~/shell.txt; "
                         "sleep 600 </dev/null >/dev/null 2>&1 & echo $! > ~/pid; " + esperarSleep +
                         "pgrep -a -u penguin -fx 'sleep 600' | cut -d' ' -f2- > ~/vigia.txt"}) == 0,
                 "estratégia alternativa");
        conferir(validar().completa && validar().sondas.at("aceso"), "aceita alternativa válida com processo ativo");
    } catch (...) {
        lab.remover();
        throw;
    }
    lab.remover();
}

void estacaoLinux(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    const auto m = manifesto("linux-station");
    conferir(th::missao::perfilTerminal(m, "pc-atlas").usuario == "penguin", "bancada do atlas");
    LaboratorioPodman lab(executor, terminais, {m.laboratorio, imagem, {}, m.host});
    lab.criar();
    const auto shell = [&lab](const std::string& linha) {
        return jogador(lab, {"sh", "-c", linha});
    };
    const auto validar = [&lab, &m] { return th::missao::validar(lab, m); };
    try {
        th::missao::preparar(lab, m);
        conferir(!validar().completa, "atlas vazio");
        conferir(shell("cd ~ && cd .. && pwd > ~/1 && cd .. && pwd > ~/2") == 0, "subir até a raiz");
        conferir(shell("cd / && cd .. && pwd > ~/3") == 0, "raiz permanece raiz");
        conferir(validar().objetivos == std::vector<bool>{true, true, false, false}, "caminho incorreto");
        conferir(shell("cd / && cd var && cd log && pwd > ~/3 && cd ~ && pwd > ~/4") == 0,
                 "descer até os registros e voltar para casa");
        conferir(validar().completa, "quatro placas");
        conferir(shell("echo /var > ~/3") == 0 && !validar().completa, "placa reversível");
        conferir(shell("cd /var/log && pwd > ~/3") == 0 && validar().completa, "caminho absoluto equivalente");
    } catch (...) {
        lab.remover();
        throw;
    }
    lab.remover();
}

void firstBoot(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    const auto m = manifesto("first-boot");
    LaboratorioPodman lab(executor, terminais, {m.laboratorio, imagem, {}, m.host});
    lab.criar();
    const auto shell = [&lab](const std::string& linha) {
        return jogador(lab, {"sh", "-c", linha});
    };
    const auto validar = [&lab, &m] { return th::missao::validar(lab, m); };
    try {
        th::missao::preparar(lab, m);
        const auto vazio = validar();
        conferir(vazio.sondas.at("disquete"), "registro legível");
        conferir(!vazio.sondas.at("turno"), "sem resposta inicial");
        conferir(shell("grep -q CALL=LUME /srv/kernel.log") == 0,
                 "registro da oficina acessível fora de treino");
        conferir(shell("echo LUME > ~/turno.txt") == 0 && validar().sondas.at("turno"),
                 "resposta opcional no Linux");
        conferir(shell("echo LUZ > ~/turno.txt") == 0 && !validar().sondas.at("turno"),
                 "alterar a resposta desfaz a leitura");
        conferir(!vazio.completa && !vazio.sondas.at("arquivo-0") && !vazio.sondas.at("pasta-0"),
                 "first boot: arquivo ainda não criado");
        conferir(shell("cd ~/treino && echo farol > sinal.txt && pwd > ~/pasta.txt") == 0, "first boot: caminho e redirecionamento");
        const auto parcial = validar();
        conferir(parcial.objetivos == std::vector<bool>{false, true, false, false, false} &&
                 !parcial.sondas.at("arquivo-0") && parcial.sondas.at("pasta-0"),
                 "first boot: progresso parcial e arquivo na pasta errada");
        conferir(shell("mv ~/treino/sinal.txt ~/sinal.txt && chmod 000 ~/sinal.txt") == 0, "first boot: arquivo ilegível");
        const auto ilegivel = validar();
        conferir(!ilegivel.objetivos.at(0) && ilegivel.sondas.at("arquivo-0") && !ilegivel.sondas.at("leitura-0"),
                 "first boot: distingue permissão de arquivo ausente");
        conferir(shell("chmod 600 ~/sinal.txt && echo sobra >> ~/sinal.txt") == 0, "first boot: conteúdo adicional");
        const auto conteudo = validar();
        conferir(!conteudo.objetivos.at(0) && conteudo.sondas.at("leitura-0"), "first boot: conteúdo divergente");
        conferir(shell("echo farol > ~/sinal.txt && ls -1 ~/treino > ~/lista.txt && cat ~/treino/boletim.txt > ~/recado.txt") == 0,
                 "first boot: recupera o arquivo original e valida leitura e listagem");
        conferir(shell("cat ~/treino/boletm.txt") != 0, "first boot: o erro é emitido pelo Linux");
        conferir(shell("cat ~/treino/boletim.txt > ~/recuperado.txt") == 0, "first boot: recupera o caminho");
        const auto recuperado = validar();
        conferir(recuperado.objetivos == std::vector<bool>{true, true, true, true, false} &&
                 recuperado.sondas.at("recuperado") && !recuperado.sondas.at("arquivo-motivo"),
                 "first boot: ainda falta interpretar o erro");
        for (const std::string motivo : {"ausente", "missing"}) {
            conferir(shell("echo " + motivo + " > ~/motivo.txt") == 0 && completa(lab, m),
                     "first boot: completa com a resposta PT ou EN, sem reiniciar");
        }
        recomecar(lab, m);
        conferir(validar().objetivos == vazio.objetivos, "first boot: reset limpa somente o laboratório da atividade");
    } catch (...) {
        lab.remover();
        throw;
    }
    lab.remover();
}

void rotaDosSinais(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    const auto m = manifesto("signal-route");
    LaboratorioPodman lab(executor, terminais, {m.laboratorio, imagem, {}, m.host});
    lab.criar();
    const auto executar = [&](const std::string& conta, const std::string& linha) {
        return lab.executar({conta, {"sh", "-c", linha}, {}, 20s}).codigo;
    };
    try {
        th::missao::preparar(lab, m);
        conferir(!completa(lab, m), "rota começa interrompida");
        conferir(executar("penguin", "echo 24101 > ~/porta") == 0, "porta norte");
        conferir(executar("visitante", "echo 24102 > ~/porta") == 0, "porta sul");
        conferir(executar("visitante", "perl /srv/rota.pl") != 0, "sem o norte não há confirmação");
        conferir(!completa(lab, m), "só as portas não bastam");
        auto norte = std::async(std::launch::async, [&] {
            return executar("penguin", "timeout 15 perl /srv/rota.pl > /tmp/rota-pronta");
        });
        conferir(executar("visitante", "timeout 10 sh -c 'until grep -q LISTEN /tmp/rota-pronta; do sleep .1; done' && perl /srv/rota.pl") == 0,
                 "sul recebe a resposta");
        conferir(norte.get() == 0 && completa(lab, m), "dois servidores e dois recibos");
        executar("visitante", "echo 24101 > ~/porta");
        conferir(!completa(lab, m), "porta alterada invalida a rota");
        executar("visitante", "echo 24102 > ~/porta");
        conferir(completa(lab, m), "recupera as portas com os recibos preservados");
    } catch (...) {
        lab.remover();
        throw;
    }
    lab.remover();
}

void revisaoEmDupla(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    const auto m = manifesto("two-penguin-review");
    LaboratorioPodman lab(executor, terminais, {m.laboratorio, imagem, {}, m.host});
    lab.remover();
    lab.criar();
    const auto comando = [&lab](const std::string& conta, const std::string& linha) {
        return lab.executar({conta, {"sh", "-c", linha}, {}, 30s}).codigo;
    };
    try {
        th::missao::preparar(lab, m);
        conferir(m.terminais.size() == 2, "duas identidades de terminal");
        conferir(comando("penguin", "test \"$(id -un)\" = penguin") == 0, "conta de edição");
        conferir(comando("visitante", "test \"$(id -un)\" = visitante") == 0, "conta de revisão");
        conferir(comando("visitante", "touch /srv/antenas/entrega/tentativa") != 0, "visitante não escreve na entrega");
        conferir(comando("penguin", "touch /srv/antenas/revisao/tentativa") != 0, "penguin não escreve na revisão");
        conferir(!completa(lab, m), "dupla: começa sem entrega");
        conferir(comando("penguin", "cp /srv/antenas/listar.sh /srv/antenas/entrega/") == 0, "cópia do script");
        conferir(!completa(lab, m), "dupla: script original não passa");
        conferir(comando("penguin", "printf '#!/bin/sh\\nprintf \"norte\\\\nleste\\\\n\"\\n' > /srv/antenas/entrega/listar.sh") == 0,
                 "grava uma saída fixa");
        conferir(!th::missao::validar(lab, m).objetivos.at(0), "dupla: saída fixa não corresponde à amostra");
        conferir(comando("penguin", "sed 's/pendente/ativa/' /srv/antenas/listar.sh > /srv/antenas/entrega/listar.sh") == 0,
                 "corrige o filtro de antenas");
        const auto parcial = th::missao::validar(lab, m);
        conferir(parcial.objetivos == std::vector<bool>{true, false} && !parcial.completa, "dupla: falta a revisão");
        conferir(comando("visitante", "echo sul > /srv/antenas/revisao/relatorio.txt") == 0, "grava relatório incorreto");
        conferir(!completa(lab, m), "dupla: relatório incorreto não passa");
        conferir(comando("visitante", "sh /srv/antenas/entrega/listar.sh > /srv/antenas/revisao/relatorio.txt") == 0,
                 "visitante executa a entrega e grava a saída");
        conferir(completa(lab, m), "dupla: revisão concluída");
        conferir(comando("root", "chown visitante /srv/antenas/entrega/listar.sh") == 0,
                 "altera a autoria do script para a conta errada");
        conferir(!completa(lab, m), "dupla: script de outra conta não passa");
        conferir(comando("root", "chown penguin /srv/antenas/entrega/listar.sh") == 0 && completa(lab, m),
                 "restaurar a autoria do script recupera a validação");
        conferir(comando("root", "chown penguin /srv/antenas/revisao/relatorio.txt") == 0,
                 "altera a autoria do relatório para a conta errada");
        conferir(!completa(lab, m), "dupla: autoria errada não passa");
        recomecar(lab, m);
        conferir(!completa(lab, m), "dupla: reinício descarta os arquivos");
    } catch (...) {
        lab.remover();
        throw;
    }
    lab.remover();
}

void rondaDosLogs(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    const auto m = manifesto("log-watch");
    conferir(th::missao::perfilTerminal(m, "pc-taberna").usuario == "penguin", "bancada da taberna");
    LaboratorioPodman lab(executor, terminais, {m.laboratorio, imagem, {}, m.host});
    lab.remover();
    lab.criar();
    const auto shell = [&lab](const std::string& linha) { return jogador(lab, {"bash", "-c", linha}); };
    const auto validar = [&lab, &m] { return th::missao::validar(lab, m); };
    try {
        th::missao::preparar(lab, m);
        conferir(!validar().completa && !validar().sondas.at("ronda-ativa"), "ronda começa pendente");
        // Casos adversariais: incluir WARN, symlink para gabarito, setores duplicados, script sem +x ou fixo.
        conferir(shell("grep -E 'ERROR|WARN' /srv/turnos/estacao.log > ~/alertas.log") == 0 && !validar().objetivos.at(0),
                 "ronda: WARN não entra em alertas.log");
        conferir(shell("ln -sf /srv/.gabarito-turnos/alertas.log ~/alertas.log") == 0 && !validar().objetivos.at(0),
                 "ronda: symlink para gabarito é recusado");
        conferir(shell("rm -f ~/alertas.log && grep 'ERROR' /srv/turnos/estacao.log > ~/alertas.log") == 0,
                 "ronda: alertas filtrados");
        conferir(shell("printf 'bomba\\ncaldeira\\nbomba\\nantena\\n' > ~/setores.txt") == 0 && !validar().objetivos.at(1),
                 "ronda: setores duplicados ou fora de ordem falham");
        conferir(shell("grep 'ERROR' /srv/turnos/estacao.log | awk '{print $3}' | sort -u > ~/setores.txt") == 0,
                 "ronda: setores únicos ordenados");
        conferir(shell("printf '#!/bin/bash\\ngrep -c ERROR \"$1\"\\n' > ~/ronda.sh") == 0, "script sem +x");
        const auto semExec = validar();
        conferir(!semExec.objetivos.at(2) && semExec.sondas.at("script-presente") && !semExec.sondas.at("script-executavel"),
                 "ronda: script sem permissão de execução falha");
        conferir(shell("printf '#!/bin/bash\\necho 4\\n' > ~/ronda.sh && chmod +x ~/ronda.sh") == 0, "script com saída fixa");
        conferir(!validar().objetivos.at(2) && !validar().sondas.at("ronda-ativa"),
                 "ronda: saída fixa falha na amostra");
        conferir(shell("printf '#!/bin/bash\\ngrep -c ERROR \"${1:-/srv/turnos/estacao.log}\"\\n' > ~/ronda.sh && chmod +x ~/ronda.sh") == 0,
                 "script bash canônico");
        const auto ok = validar();
        conferir(ok.completa && ok.sondas.at("ronda-ativa"), "ronda: solução canônica completa");
        // Degradação e estratégia alternativa válida (cut + sort | uniq + wc -l em /bin/sh).
        conferir(shell("chmod -x ~/ronda.sh") == 0 && !validar().completa && !validar().sondas.at("ronda-ativa"),
                 "ronda: remover +x degrada a sonda");
        conferir(shell("awk '$2 == \"ERROR\"' /srv/turnos/estacao.log > ~/alertas.log && "
                       "cut -d' ' -f3 ~/alertas.log | sort | uniq > ~/setores.txt && "
                       "printf '#!/bin/sh\\ngrep ERROR \"$1\" | wc -l\\n' > ~/ronda.sh && chmod u+x ~/ronda.sh") == 0,
                 "ronda: estratégia alternativa");
        conferir(validar().completa && validar().sondas.at("ronda-ativa"), "ronda: alternativa válida aceita");
    } catch (...) {
        lab.remover();
        throw;
    }
    lab.remover();
}

void pulsoDoGerador(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
    const auto m = manifesto("service-pulse");
    conferir(th::missao::perfilTerminal(m, "pc-gerador").usuario == "penguin", "bancada do gerador");
    LaboratorioPodman lab(executor, terminais, {m.laboratorio, imagem, {}, m.host});
    lab.remover();
    lab.criar();
    const auto shell = [&lab](const std::string& linha) { return jogador(lab, {"bash", "-c", linha}); };
    const auto validar = [&lab, &m](bool aoVivo = true) { return th::missao::validar(lab, m, aoVivo); };
    try {
        th::missao::preparar(lab, m);
        conferir(!validar().completa && !validar().sondas.at("pulso-ativo"), "gerador começa parado");
        // Adversarial 1: sobrescrever com > destrói TURNO=INICIO.
        conferir(shell("/srv/gerador/verificar.sh > ~/diario-gerador.txt 2> ~/erros-gerador.log") == 0, "sobrescreve diário");
        const auto sobrescrito = validar();
        conferir(!sobrescrito.objetivos.at(0) && !sobrescrito.sondas.at("cabecalho-preservado"),
                 "gerador: sobrescrever cabeçalho com > é recusado");
        // Restaura cabeçalho e usa >> e 2>.
        conferir(shell("printf 'TURNO=INICIO\\n' > ~/diario-gerador.txt && "
                       "/srv/gerador/verificar.sh >> ~/diario-gerador.txt 2> ~/erros-gerador.log") == 0,
                 "anexa stdout e redireciona stderr");
        conferir(validar().objetivos.at(0), "gerador: >> e 2> passam");
        // Adversarial 2: fabricar ~/pulso.estado sem serviço rodando não passa ao vivo.
        conferir(shell("echo 'modo=estavel' > /srv/gerador/conf/pulso.conf && echo '99999:estavel' > ~/pulso.estado") == 0,
                 "fabrica estado sem serviço");
        conferir(!validar().completa && !validar().sondas.at("pulso-ativo"), "gerador: estado fabricado sem processo falha");
        // Inicia serviço em modo instável, edita para estável e recarrega ao vivo com SIGHUP sem mudar o PID!
        conferir(shell("echo 'modo=instavel' > /srv/gerador/conf/pulso.conf; "
                       "/srv/gerador/pulso.sh </dev/null >/dev/null 2>&1 & echo $! > ~/gerador.pid; "
                       "i=0; until grep -q ':instavel' ~/pulso.estado 2>/dev/null || [ $i -ge 40 ]; do sleep 0.05; i=$((i+1)); done") == 0,
                 "inicia serviço em modo instavel");
        const auto instavel = validar();
        conferir(!instavel.completa && instavel.sondas.at("servico-rodando") && !instavel.sondas.at("pulso-ativo"),
                 "gerador: rodando em modo instavel ainda não está operacional");
        conferir(shell("sed -i 's/instavel/estavel/' /srv/gerador/conf/pulso.conf && kill -HUP $(cat ~/gerador.pid) && "
                       "i=0; until grep -q ':estavel' ~/pulso.estado 2>/dev/null; do [ $i -ge 40 ] && exit 1; sleep 0.05; i=$((i+1)); done") == 0,
                 "recarrega serviço com SIGHUP");
        const auto ativo = validar();
        conferir(ativo.completa && ativo.sondas.at("pulso-ativo"), "gerador: SIGHUP recarrega e completa missão");
        // Encerra com SIGTERM: cai ao vivo mas checkpoint de arquivos segue válido.
        conferir(shell("kill -TERM $(cat ~/gerador.pid); "
                       "i=0; while kill -0 $(cat ~/gerador.pid) 2>/dev/null && [ $i -ge 0 ] && [ $i -lt 40 ]; do sleep 0.05; i=$((i+1)); done") == 0,
                 "encerra serviço com SIGTERM");
        const auto parado = validar();
        conferir(!parado.completa && !parado.sondas.at("pulso-ativo"), "gerador: SIGTERM desativa serviço ao vivo");
        conferir(validar(false).completa, "gerador: checkpoint de arquivos continua válido sem o processo");
    } catch (...) {
        lab.remover();
        throw;
    }
    lab.remover();
}

void cenario(th::processo::ExecutorPosix& executor, th::processo::AbridorPty& terminais) {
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

// Sem argumento roda todas as missões; com o nome de uma, só ela. O CTest registra uma entrada por
// missão (integracao_missao_<nome>) para rodá-las em paralelo, cada uma no seu contêiner.
int main(int argc, char** argv) {
    const std::string so = argc > 1 ? argv[1] : "";
    th::processo::ExecutorPosix executor;
    if (!th::teste::podmanRootless(executor)) {
        std::cout << "sem Podman rootless: teste ignorado (integracao_podman confere a recusa)\n";
        return th::teste::ignorado;
    }
    bool achou = false;
    try {
        th::processo::AbridorPty terminais;
        th::teste::garantirImagem(executor);
        const std::map<std::string, decltype(&cenario)> atividades{
            {"permission-gate", cenario}, {"night-watch", vigia}, {"log-watch", rondaDosLogs}, {"service-pulse", pulsoDoGerador}, {"linux-station", estacaoLinux}, {"first-boot", firstBoot}, {"signal-route", rotaDosSinais}, {"two-penguin-review", revisaoEmDupla}};
        for (const auto& [nome, testar] : atividades) {
            if (so.empty() || so == nome) {
                testar(executor, terminais);
                achou = true;
            }
        }
        for (const Caso& caso : casosDaCampanha()) {
            if (so.empty() || so == caso.nome) {
                missaoDaCampanha(executor, terminais, caso);
                achou = true;
            }
        }
    } catch (const std::exception& erro) {
        std::cerr << "erro: " << erro.what() << '\n';
        return EXIT_FAILURE;
    }
    if (!achou) {
        // O CTest registra todo manifesto de content/missions: uma missão validável sem casos aqui é
        // uma lacuna de cobertura e falha; uma sem validação (o treino) não tem o que conferir.
        try {
            conferir(!manifesto(so).validavel(), so + ": missão validável sem casos em integracao_missao.cpp");
        } catch (const std::exception& erro) {
            std::cerr << "erro: " << so << ": " << erro.what() << '\n';
            return EXIT_FAILURE;
        }
        std::cout << so << ": missão sem validação, nada a conferir\n";
    }
    return th::teste::encerrar(so.empty() ? "integracao_missao" : ("integracao_missao " + so).c_str());
}
