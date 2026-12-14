#include <algorithm>
// Manifesto e validador de missões (ADR 0006), com um laboratório falso. A semântica real de
// permissões (chmod, grupos, ACL) é conferida contra Podman de verdade em integracao_podman.cpp.
#include "missao/manifesto.hpp"
#include "missao/validador.hpp"
#include "verificacao.hpp"

#include <filesystem>
#include <fstream>
#include <functional>
#include <sstream>

namespace {

using namespace th;
using namespace th::missao;
using teste::conferir;
using teste::lanca;

class LaboratorioFalso final : public laboratorio::Laboratorio {
public:
    std::function<nucleo::ResultadoProcesso(const laboratorio::Execucao&)> responder;
    std::vector<laboratorio::Execucao> execucoes;

    const std::string& nome() const noexcept override { return nome_; }
    bool existe() override { return true; }
    void criar() override {}
    nucleo::ResultadoProcesso executar(const laboratorio::Execucao& e) override {
        execucoes.push_back(e);
        return responder(e);
    }
    std::unique_ptr<nucleo::CanalTerminal> abrirSessao(const std::string&, nucleo::TamanhoTerminal) override {
        return nullptr;
    }
    void reiniciar() override {}
    void remover() override {}

private:
    std::string nome_ = "th-falso";
};

nucleo::ResultadoProcesso resultado(int codigo, std::string saida = {}) {
    nucleo::ResultadoProcesso r;
    r.codigo = codigo;
    r.saida = std::move(saida);
    return r;
}

const char* exemplo = R"({
  "nome": "porta", "laboratorio": "th-porta", "usuario": "penguin", "host": "oficina", "titulo": "Porta",
  "preparacao": [{"como": "root", "comando": ["tee", "/srv/a"], "entrada": "x\n"}],
  "objetivos": [
    {"texto": "porta lê", "verificacoes": [{"como": "porta", "comando": ["cat", "/srv/a"], "espera": "sucesso", "saida": "x\n"}]},
    {"texto": "visitante não lê", "verificacoes": [{"como": "visitante", "comando": ["cat", "/srv/a"], "espera": "falha"}]}
  ]
})";

void testarLeitura() {
    const Manifesto m = lerManifesto(exemplo);
    conferir(m.nome == "porta" && m.laboratorio == "th-porta" && m.host == "oficina", "campos básicos");
    conferir(m.preparacao.size() == 1 && m.preparacao[0].entrada == "x\n", "preparação com stdin");
    conferir(m.objetivos.size() == 2 && m.objetivos[1].verificacoes[0].espera == Espera::Falha, "espera falha");
    conferir(m.objetivos[0].verificacoes[0].saida == "x\n", "saída esperada");
    conferir(m.validavel(), "todos os objetivos têm verificação");

    const Manifesto orientacao = lerManifesto(
        R"({"nome":"t","laboratorio":"th-t","usuario":"penguin","host":"h","titulo":"T","objetivos":["ls"]})");
    conferir(!orientacao.validavel() && orientacao.objetivos[0].texto == "ls", "objetivo só de texto não é validável");
    conferir(orientacao.dicas.empty(), "sem dicas, lista vazia");
    const Manifesto comDicas = lerManifesto(
        R"({"nome":"t","laboratorio":"th-t","usuario":"penguin","host":"h","titulo":"T","objetivos":["ls"],"dicas":["a","b"]})");
    conferir(comDicas.dicas == std::vector<std::string>{"a", "b"}, "dicas em ordem");
    conferir(lanca<ErroManifesto>([] {
                 (void)lerManifesto(R"({"nome":"t","laboratorio":"th-t","usuario":"penguin","host":"h","titulo":"T","objetivos":["ls"],"dicas":[1]})");
             }),
             "dica que não é texto");
}

void testarVersao() {
    const auto comVersao = [](std::string_view versao) {
        std::string json(exemplo);
        json.insert(1, std::string(R"("versao":)") + std::string(versao) + ',');
        return lerManifesto(json);
    };
    conferir(lerManifesto(exemplo).nome == comVersao("1").nome, "aceita a versão atual e o formato legado");
    for (const std::string_view invalida : {"0", "2", "1.5", "true", R"("1")", "null"}) {
        conferir(lanca<ErroManifesto>([&] { (void)comVersao(invalida); }),
                 "recusa versão inválida ou não suportada: " + std::string(invalida));
    }
}

void testarTerminais() {
    const auto legado = lerManifesto(exemplo);
    conferir(perfilTerminal(legado, "").id == "crt" && perfilTerminal(legado, "crt").usuario == "penguin",
             "a missão existente preserva o CRT e a conta padrão");
    conferir(lanca<ErroManifesto>([&] { (void)perfilTerminal(legado, "pc-revisao"); }),
             "o CRT é o único terminal da missão existente");
    const auto comTerminais = [](std::string_view terminais) {
        std::string json(exemplo);
        json.insert(json.find('{') + 1, std::string(R"("terminais":)") + std::string(terminais) + ',');
        return lerManifesto(json);
    };
    const auto dupla = comTerminais(R"([
        {"id":"pc-edicao","usuario":"penguin","papel":"Edição"},
        {"id":"pc-revisao","usuario":"visitante","papel":"Revisão"}
    ])");
    conferir(perfilTerminal(dupla, "pc-edicao").usuario == "penguin" &&
             perfilTerminal(dupla, "pc-revisao").usuario == "visitante", "cada PC tem sua própria conta");
    conferir(lanca<ErroManifesto>([&] { (void)perfilTerminal(dupla, ""); }),
             "a missão com papéis exige uma identidade explícita");
    conferir(lanca<ErroManifesto>([&] { (void)comTerminais(R"([{"id":"pc","usuario":"root","papel":"Revisão"}])"); }),
             "perfil de jogador como root é recusado");
    conferir(lanca<ErroManifesto>([&] {
                 (void)comTerminais(R"([{"id":"pc","usuario":"penguin","papel":"Edição"},
                                        {"id":"pc","usuario":"visitante","papel":"Revisão"}])");
             }), "terminais duplicados são recusados");
}

void testarRecusas() {
    const auto recusa = [](const std::string& json) { return lanca<ErroManifesto>([&] { (void)lerManifesto(json); }); };
    conferir(recusa("[]"), "não é objeto");
    conferir(recusa(R"({"nome":"t","laboratorio":"lab","usuario":"penguin","host":"h","titulo":"T","objetivos":["a"]})"),
             "laboratório sem prefixo th-");
    conferir(recusa(R"({"nome":"t","laboratorio":"th-t","usuario":"Root!","host":"h","titulo":"T","objetivos":["a"]})"),
             "usuário inválido");
    conferir(recusa(R"({"nome":"t","laboratorio":"th-t","usuario":"penguin","host":"h","titulo":"T","objetivos":[]})"),
             "sem objetivos");
    conferir(recusa(R"({"nome":"t","laboratorio":"th-t","usuario":"penguin","host":"h","titulo":"T","objetivos":[
        {"texto":"a","verificacoes":[{"como":"root","comando":["-rf"],"espera":"sucesso"}]}]})"),
             "comando começando com -");
    conferir(recusa(R"({"nome":"t","laboratorio":"th-t","usuario":"penguin","host":"h","titulo":"T","objetivos":[
        {"texto":"a","verificacoes":[{"como":"root","comando":["ls"],"espera":"talvez"}]}]})"),
             "espera desconhecida");
}

void testarValidacao() {
    const Manifesto m = lerManifesto(exemplo);
    LaboratorioFalso lab;
    bool porta = false, visitante = false;
    lab.responder = [&](const laboratorio::Execucao& e) {
        if (e.usuario == "porta") {
            return porta ? resultado(0, "x\n") : resultado(1);
        }
        return visitante ? resultado(0, "x\n") : resultado(1);
    };
    ResultadoValidacao r = validar(lab, m);
    conferir(r.objetivos == std::vector<bool>{false, true} && !r.completa, "estado inicial: só o visitante barrado");
    porta = true;
    r = validar(lab, m);
    conferir(r.objetivos == std::vector<bool>{true, true} && r.completa, "porta lê e visitante não: completa");
    visitante = true; // o jeito errado: abrir para todo mundo
    r = validar(lab, m);
    conferir(!r.completa && !r.objetivos[1], "permissão demais não passa");
    conferir(lab.execucoes.back().usuario == "visitante" && lab.execucoes.back().comando.front() == "cat",
             "cada verificação roda como a identidade dela");

    lab.responder = [](const laboratorio::Execucao&) { return resultado(0, "outra coisa\n"); };
    conferir(!validar(lab, m).objetivos[0], "saída diferente da esperada não conta");
    lab.responder = [](const laboratorio::Execucao&) {
        auto atrasado = resultado(0, "x\n");
        atrasado.estourouPrazo = true;
        return atrasado;
    };
    const auto prazo = validar(lab, m);
    conferir(!prazo.objetivos[0] && !prazo.observados[0], "prazo esgotado deixa a observação inconclusiva");
    for (const int operacional : {125, 126, 127, 137}) {
        lab.responder = [operacional](const laboratorio::Execucao& e) {
            return e.usuario == "porta" ? resultado(0, "x\n") : resultado(operacional);
        };
        conferir(!validar(lab, m).objetivos[1],
                 "falha operacional (código " + std::to_string(operacional) + ") não conta como acesso negado");
    }
}

// Verificações como root não seguem links do jogador: um caminho desviado reprova a verificação.
void testarLinks() {
    const Manifesto m = lerManifesto(R"({
      "nome": "b", "laboratorio": "th-b", "usuario": "penguin", "host": "h", "titulo": "B",
      "objetivos": [
        {"texto": "cópia", "verificacoes": [{"como": "root", "comando": ["cmp", "-s", "/srv/backup/d.txt", "/srv/.gabarito/d.txt"], "espera": "sucesso"}]},
        {"texto": "link", "verificacoes": [{"como": "root", "comando": ["test", "-L", "/home/penguin/atalho"], "espera": "sucesso", "segue_links": true}]},
        {"texto": "penguin", "verificacoes": [{"como": "penguin", "comando": ["cat", "/home/penguin/x"], "espera": "sucesso"}]}
      ]})");
    LaboratorioFalso lab;
    std::string resolvido = "/srv/backup/d.txt";
    lab.responder = [&](const laboratorio::Execucao& e) {
        if (e.comando.front() == "realpath") {
            return resultado(0, resolvido + "\n/srv/.gabarito/d.txt\n");
        }
        return resultado(0);
    };
    ResultadoValidacao r = validar(lab, m);
    conferir(r.objetivos == std::vector<bool>{true, true, true}, "sem links, tudo confere");
    const auto& pedido = lab.execucoes.front();
    conferir(pedido.usuario == "root" && pedido.comando ==
                 std::vector<std::string>{"realpath", "-m", "--", "/srv/backup/d.txt", "/srv/.gabarito/d.txt"},
             "um só realpath, só com os caminhos das verificações como root sem segue_links");

    resolvido = "/srv/.gabarito/d.txt"; // ln -s /srv/.gabarito/d.txt /srv/backup/d.txt
    lab.execucoes.clear();
    r = validar(lab, m);
    conferir(!r.objetivos[0], "link para o gabarito não passa, mesmo com o cmp dando certo");
    conferir(r.objetivos[1] && r.objetivos[2], "segue_links e outras identidades não são afetados");
    conferir(std::none_of(lab.execucoes.begin(), lab.execucoes.end(),
                          [](const laboratorio::Execucao& e) { return e.comando.front() == "cmp"; }),
             "a verificação desviada nem roda");

    lab.responder = [](const laboratorio::Execucao& e) { return e.comando.front() == "realpath" ? resultado(1) : resultado(0); };
    conferir(!validar(lab, m).objetivos[0], "realpath que falha: na dúvida, não passa");
    conferir(lanca<ErroManifesto>([] {
                 (void)lerManifesto(R"({"nome":"t","laboratorio":"th-t","usuario":"penguin","host":"h","titulo":"T","objetivos":[
                   {"texto":"a","verificacoes":[{"como":"root","comando":["ls"],"espera":"sucesso","segue_links":"sim"}]}]})");
             }),
             "segue_links precisa ser booleano");
}

void testarAoVivoELote() {
    const Manifesto m = lerManifesto(R"({
      "nome": "v", "laboratorio": "th-v", "usuario": "penguin", "host": "h", "titulo": "V",
      "validacao_em_lote": true,
      "objetivos": [
        {"texto": "arquivo", "verificacoes": [
          {"como": "root", "comando": ["test", "-f", "/home/penguin/a"], "espera": "sucesso"},
          {"como": "root", "comando": ["test", "-f", "/home/penguin/b"], "espera": "sucesso"}
        ]},
        {"texto": "vivo", "verificacoes": [
          {"como": "penguin", "comando": ["test", "-f", "/home/penguin/v"], "espera": "sucesso"},
          {"como": "penguin", "comando": ["pgrep", "-fx", "sleep 600"], "espera": "sucesso", "ao_vivo": true}
        ]}
      ]})");
    conferir(m.objetivos[1].verificacoes[1].aoVivo, "ao_vivo é lido do manifesto");
    conferir(lanca<ErroManifesto>([] {
                 (void)lerManifesto(R"({"nome":"t","laboratorio":"th-t","usuario":"penguin","host":"h","titulo":"T","objetivos":[
                   {"texto":"a","verificacoes":[{"como":"penguin","comando":["ls"],"espera":"sucesso","ao_vivo":"sim"}]}]})");
             }),
             "ao_vivo precisa ser booleano");

    LaboratorioFalso lab;
    std::string saidaPenguin = "10"; // arquivo presente, processo ausente
    lab.responder = [&](const laboratorio::Execucao& e) {
        if (e.comando.front() == "realpath") {
            return resultado(0, "/home/penguin/a\n/home/penguin/b\n");
        }
        if (e.usuario == "root") {
            return resultado(0, "11");
        }
        return resultado(0, saidaPenguin);
    };
    const auto fabricado = validar(lab, m, true);
    conferir(fabricado.objetivos == std::vector<bool>{true, false} && !fabricado.completa,
             "fabricar o arquivo sem processo vivo não conclui");
    conferir(lab.execucoes.size() == 3, "lote agrupa root e penguin separadamente (1 realpath + 2 lotes)");

    lab.execucoes.clear();
    lab.responder = [](const laboratorio::Execucao& e) {
        if (e.comando.front() == "realpath") {
            return resultado(0, "/home/penguin/a\n/home/penguin/b\n");
        }
        return resultado(0, e.usuario == "root" ? "11" : "");
    };
    const auto copia = validar(lab, m, false);
    conferir(copia.objetivos == std::vector<bool>{true, true} && copia.completa,
             "conferência de checkpoint ignora verificação ao_vivo e preserva arquivos");

    lab.execucoes.clear();
    lab.responder = [](const laboratorio::Execucao& e) {
        if (e.comando.front() == "realpath") {
            return resultado(0, "/etc/passwd\n/home/penguin/b\n");
        }
        return resultado(0, "11");
    };
    const auto desviado = validar(lab, m, true);
    conferir(!desviado.objetivos[0], "lote como root não executa nem aprova caminho desviado por link");
}

void testarPreparo() {
    const Manifesto m = lerManifesto(exemplo);
    LaboratorioFalso lab;
    lab.responder = [](const laboratorio::Execucao&) { return resultado(0); };
    preparar(lab, m);
    conferir(lab.execucoes.size() == 1 && lab.execucoes[0].usuario == "root" && lab.execucoes[0].entrada == "x\n",
             "preparação roda como root com stdin");
    lab.responder = [](const laboratorio::Execucao&) { return resultado(1); };
    conferir(lanca<laboratorio::ErroLaboratorio>([&] { preparar(lab, m); }), "passo que falha interrompe a preparação");
}

void testarManifestosDoJogo() {
    int lidos = 0;
    for (const auto& entrada : std::filesystem::directory_iterator(TH_PASTA_MISSOES)) {
        if (entrada.path().extension() != ".json") {
            continue;
        }
        std::ifstream arquivo(entrada.path());
        std::stringstream conteudo;
        conteudo << arquivo.rdbuf();
        try {
            const Manifesto m = lerManifesto(conteudo.str());
            conferir(entrada.path().stem() == m.nome, "arquivo com o nome da missão: " + m.nome);
            ++lidos;
        } catch (const ErroManifesto& erro) {
            conferir(false, entrada.path().filename().string() + ": " + erro.what());
        }
    }
    conferir(lidos >= 5, "treino e as quatro missões da campanha em content/missions");
    std::ifstream arquivo(std::filesystem::path(TH_PASTA_MISSOES) / "permission-gate.json");
    std::stringstream conteudo;
    conteudo << arquivo.rdbuf();
    conferir(lerManifesto(conteudo.str()).validavel(), "a Permission Gate é validável");
}

} // namespace

int main() {
    testarLeitura();
    testarVersao();
    testarTerminais();
    testarRecusas();
    testarValidacao();
    testarLinks();
    testarAoVivoELote();
    testarPreparo();
    testarManifestosDoJogo();
    return teste::encerrar("missao");
}
