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

int main() {
    basicos();
    laboratorio();
    executar();
    sessao();
    imagem();
    return th::teste::encerrar("cli");
}
