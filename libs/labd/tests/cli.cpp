#include "app/cli.hpp"
#include "verificacao.hpp"

#include <string>
#include <vector>

namespace {

using th::app::Acao;
using th::app::interpretar;
using th::teste::conferir;
using th::teste::lanca;
using Args = std::vector<std::string>;

void basicos() {
    conferir(interpretar({}).acao == Acao::Ajuda, "sem argumentos mostra ajuda");
    conferir(interpretar({"--versao"}).acao == Acao::Versao, "versão");
    conferir(interpretar({"--diagnostico"}).acao == Acao::Diagnostico, "diagnóstico");
    conferir(lanca([] { interpretar({"--nao-existe"}); }), "opção desconhecida lança");
}

void laboratorio() {
    const auto criar = interpretar({"lab", "criar", "th-gate"});
    conferir(criar.acao == Acao::LabCriar && criar.nome == "th-gate", "lab criar");
    conferir(interpretar({"lab", "reiniciar", "th-gate"}).acao == Acao::LabReiniciar, "lab reiniciar");
    conferir(interpretar({"lab", "remover", "th-gate"}).acao == Acao::LabRemover, "lab remover");
    conferir(interpretar({"lab", "limpar"}).acao == Acao::LabLimpar, "lab limpar");
    conferir(lanca([] { interpretar({"lab", "criar"}); }), "lab criar sem nome lança");
    conferir(lanca([] { interpretar({"lab", "explodir", "th-gate"}); }), "subcomando desconhecido lança");
}

void executar() {
    const auto c = interpretar({"lab", "executar", "th-gate", "penguin", "--", "ls", "-la", "/home"});
    conferir(c.acao == Acao::LabExecutar && c.usuario == "penguin", "lab executar");
    conferir(c.comando == Args{"ls", "-la", "/home"}, "comando depois de -- preservado");
    conferir(lanca([] { interpretar({"lab", "executar", "th-gate", "penguin", "ls"}); }), "sem -- lança");
    conferir(lanca([] { interpretar({"lab", "executar", "th-gate", "penguin", "--"}); }), "comando vazio lança");
}

void sessao() {
    const auto c = interpretar({"lab", "sessao", "th-gate", "penguin"});
    conferir(c.acao == Acao::LabSessao && c.nome == "th-gate" && c.usuario == "penguin", "lab sessao");
    conferir(lanca([] { interpretar({"lab", "sessao", "th-gate"}); }), "lab sessao sem usuário lança");
    conferir(lanca([] { interpretar({"lab", "sessao", "th-gate", "penguin", "bash"}); }), "lab sessao não aceita comando");
}

void imagem() {
    const auto c = interpretar({"imagem", "construir", "environments/lab-debian"});
    conferir(c.acao == Acao::ImagemConstruir && c.contexto == "environments/lab-debian", "imagem construir");
    conferir(lanca([] { interpretar({"imagem"}); }), "imagem sem subcomando lança");
}

} // namespace

void servir() {
    const auto descarte = interpretar({"campanha", "remover", std::string(32, 'b')});
    conferir(descarte.acao == th::app::Acao::CampanhaRemover && descarte.campanha == std::string(32, 'b'), "descarte explícito");
    conferir(lanca([] { interpretar({"campanha", "remover", "../save"}); }), "descarte recusa caminho");
    conferir(lanca([] { interpretar({"campanha", "remover"}); }), "descarte exige identidade");
    conferir(lanca([] { interpretar({"campanha", "limpar", std::string(32, 'a')}); }), "sem limpeza global de campanhas");
    using th::app::Acao;
    const auto padrao = interpretar({"servir"});
    conferir(padrao.acao == Acao::Servir && padrao.historico == 10000, "servir com histórico padrão");
    conferir(interpretar({"servir", "--historico", "50000"}).historico == 50000, "servir --historico");
    conferir(lanca([] { interpretar({"servir", "--historico", "10"}); }), "histórico pequeno demais lança");
    conferir(lanca([] { interpretar({"servir", "--historico", "999999999"}); }), "histórico grande demais lança");
    conferir(lanca([] { interpretar({"servir", "--historico", "5000x"}); }), "histórico com lixo lança");
    conferir(lanca([] { interpretar({"servir", "extra"}); }), "servir com argumento estranho lança");
    const std::string campanha(32, 'a');
    const auto salvar = interpretar({"campanha", "salvar", campanha, "who-am-i"});
    conferir(salvar.acao == Acao::CampanhaSalvar && salvar.campanha == campanha && salvar.nome == "who-am-i",
             "checkpoint recebe a identidade e a missão");
    conferir(lanca([&] { interpretar({"campanha", "salvar", campanha}); }), "checkpoint exige missão");
    const auto isolado = interpretar({"servir", "--campanha", campanha, "--historico", "5000"});
    conferir(isolado.campanha == campanha && isolado.historico == 5000, "campanha e histórico");
    for (const auto& invalida : {"../save", "abc", "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", "--root"}) {
        conferir(lanca([&] { interpretar({"servir", "--campanha", invalida}); }), "campanha inválida recusada");
    }
    conferir(lanca([&] { interpretar({"servir", "--campanha", campanha, "--campanha", campanha}); }),
             "não muda campanha durante uma conexão");
}

int main() {
    servir();
    basicos();
    laboratorio();
    executar();
    sessao();
    imagem();
    return th::teste::encerrar("cli");
}
