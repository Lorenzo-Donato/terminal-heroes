// Testes de unidade do backend Podman com um executor falso: conferem a ordem das chamadas
// e o tratamento de cada código de saída sem precisar do Podman instalado.
#include "laboratorio/laboratorio_podman.hpp"
#include "verificacao.hpp"

#include <deque>
#include <memory>
#include <string>
#include <vector>

namespace {

using th::nucleo::PedidoProcesso;
using th::nucleo::ResultadoProcesso;
using th::teste::conferir;
using th::teste::lanca;

class ExecutorRoteirizado final : public th::nucleo::ExecutorDeProcessos {
public:
    std::vector<PedidoProcesso> pedidos;
    std::deque<ResultadoProcesso> respostas;

    void responder(int codigo, std::string saida = {}, std::string erro = {}) {
        ResultadoProcesso resultado;
        resultado.codigo = codigo;
        resultado.saida = std::move(saida);
        resultado.erro = std::move(erro);
        respostas.push_back(resultado);
    }

    ResultadoProcesso executar(const PedidoProcesso& pedido) override {
        pedidos.push_back(pedido);
        if (respostas.empty()) {
            throw std::logic_error("executor sem resposta roteirizada");
        }
        ResultadoProcesso resultado = respostas.front();
        respostas.pop_front();
        return resultado;
    }

    [[nodiscard]] std::string subcomando(std::size_t indice) const {
        const auto& argumentos = pedidos.at(indice).argumentos;
        return argumentos.at(1) + (argumentos.at(1) == "container" ? " " + argumentos.at(2) : "");
    }
};

// Abridor falso: grava o pedido e devolve um canal que já terminou.
class TerminaisGravados final : public th::nucleo::AbridorDeTerminais {
public:
    std::vector<th::nucleo::PedidoTerminal> pedidos;

    std::unique_ptr<th::nucleo::CanalTerminal> abrir(const th::nucleo::PedidoTerminal& pedido) override {
        pedidos.push_back(pedido);
        return std::make_unique<CanalEncerrado>();
    }

private:
    class CanalEncerrado final : public th::nucleo::CanalTerminal {
    public:
        void escrever(std::string_view) override {}
        std::string ler(std::chrono::milliseconds) override { return {}; }
        void redimensionar(th::nucleo::TamanhoTerminal) override {}
        bool ativo() override { return false; }
        std::optional<int> codigoSaida() override { return 0; }
        int encerrar() override { return 0; }
    };
};

TerminaisGravados terminais;

th::laboratorio::EspecificacaoLaboratorio especificacao() {
    return {"th-gate", "localhost/th/lab:0.1", {}};
}

void criarQuandoNaoExiste() {
    ExecutorRoteirizado executor;
    executor.responder(1); // container exists: não
    executor.responder(0, "abc123\n");
    th::laboratorio::LaboratorioPodman lab(executor, terminais, especificacao());
    lab.criar();
    conferir(executor.pedidos.size() == 2, "criar consulta e depois cria");
    conferir(executor.subcomando(0) == "container exists" && executor.subcomando(1) == "run", "ordem exists, run");
}

void criarQuandoJaExiste() {
    ExecutorRoteirizado executor;
    executor.responder(0);
    th::laboratorio::LaboratorioPodman lab(executor, terminais, especificacao());
    conferir(lanca<th::laboratorio::ErroLaboratorio>([&] { lab.criar(); }), "criar lança se já existe");
    conferir(executor.pedidos.size() == 1, "não tenta criar por cima");
}

void falhaDoBackend() {
    ExecutorRoteirizado executor;
    executor.responder(1);
    executor.responder(125, {}, "Error: image not known");
    th::laboratorio::LaboratorioPodman lab(executor, terminais, especificacao());
    bool mensagemUtil = false;
    try {
        lab.criar();
    } catch (const th::laboratorio::ErroLaboratorio& erro) {
        mensagemUtil = std::string(erro.what()).find("image not known") != std::string::npos;
    }
    conferir(mensagemUtil, "erro do podman chega na mensagem");

    ExecutorRoteirizado quebrado;
    quebrado.responder(125, {}, "cannot connect");
    th::laboratorio::LaboratorioPodman lab2(quebrado, terminais, especificacao());
    conferir(lanca<th::laboratorio::ErroLaboratorio>([&] { (void)lab2.existe(); }), "exists com erro lança");
}

void executarDevolveCodigoDoComando() {
    ExecutorRoteirizado executor;
    executor.responder(1, {}, "test: falso");
    th::laboratorio::LaboratorioPodman lab(executor, terminais, especificacao());
    const ResultadoProcesso resultado = lab.executar({"operador", {"test", "-w", "/srv/a b"}, "dados", std::chrono::seconds(3)});
    conferir(resultado.codigo == 1, "código do comando volta sem exceção");
    const PedidoProcesso& pedido = executor.pedidos.at(0);
    conferir(pedido.entrada == "dados" && pedido.prazo == std::chrono::seconds(3), "entrada e prazo repassados");
    conferir(pedido.argumentos.back() == "/srv/a b", "caminho com espaço continua um argumento");

    executor.responder(125, {}, "no such container");
    conferir(lanca<th::laboratorio::ErroLaboratorio>([&] { (void)lab.executar({"penguin", {"id"}, {}, std::chrono::seconds(1)}); }),
             "125 do podman exec vira erro do laboratório");
    conferir(lanca([&] { (void)lab.executar({"root:0", {"id"}, {}, std::chrono::seconds(1)}); }),
             "usuário inválido é recusado antes de chamar o podman");
}

void reiniciarERemover() {
    ExecutorRoteirizado executor;
    executor.responder(0); // exists (remover)
    executor.responder(0); // rm
    executor.responder(1); // exists (criar)
    executor.responder(0); // run
    th::laboratorio::LaboratorioPodman lab(executor, terminais, especificacao());
    lab.reiniciar();
    conferir(executor.subcomando(1) == "rm" && executor.subcomando(3) == "run", "reiniciar remove e recria");

    ExecutorRoteirizado vazio;
    vazio.responder(1);
    th::laboratorio::LaboratorioPodman inexistente(vazio, terminais, especificacao());
    inexistente.remover();
    conferir(vazio.pedidos.size() == 1, "remover é idempotente");
}

void sessaoDeTerminal() {
    ExecutorRoteirizado executor;
    executor.responder(0); // container exists
    th::laboratorio::LaboratorioPodman lab(executor, terminais, especificacao());
    terminais.pedidos.clear();
    auto canal = lab.abrirSessao("penguin", {100, 30});
    conferir(canal != nullptr, "sessão aberta");
    conferir(terminais.pedidos.size() == 1, "um terminal pedido");
    const auto& pedido = terminais.pedidos.front();
    conferir(pedido.tamanho == th::nucleo::TamanhoTerminal{100, 30}, "tamanho repassado ao terminal");
    conferir(pedido.argumentos == th::laboratorio::argumentosSessao("th-gate", "penguin"), "argv da sessão do Podman");

    ExecutorRoteirizado vazio;
    vazio.responder(1); // não existe
    th::laboratorio::LaboratorioPodman inexistente(vazio, terminais, especificacao());
    conferir(lanca<th::laboratorio::ErroLaboratorio>([&] { (void)inexistente.abrirSessao("penguin", {}); }),
             "sessão em laboratório inexistente falha");
    conferir(lanca([&] { (void)lab.abrirSessao("Root;rm", {}); }), "usuário inválido rejeitado antes do Podman");
    conferir(terminais.pedidos.size() == 1, "nenhum terminal aberto nos casos de erro");
}

void limpezaDeOrfaos() {
    ExecutorRoteirizado executor;
    executor.responder(0, "th-velho\n../malicioso\nth-outro\n");
    executor.responder(0);
    executor.responder(0);
    const auto removidos = th::laboratorio::limparOrfaos(executor);
    conferir(removidos == std::vector<std::string>{"th-velho", "th-outro"}, "remove só nomes válidos do jogo");
    conferir(executor.pedidos.size() == 3, "nome inválido nunca vira argumento");
}

void validacaoNaConstrucao() {
    ExecutorRoteirizado executor;
    conferir(lanca([&] { th::laboratorio::LaboratorioPodman lab(executor, terminais, {"gate", "lab:1", {}}); }),
             "nome inválido recusado na construção");
    conferir(executor.pedidos.empty(), "nada executado com especificação inválida");
}

} // namespace

int main() {
    criarQuandoNaoExiste();
    criarQuandoJaExiste();
    falhaDoBackend();
    executarDevolveCodigoDoComando();
    reiniciarERemover();
    sessaoDeTerminal();
    limpezaDeOrfaos();
    validacaoNaConstrucao();
    return th::teste::encerrar("laboratorio_podman");
}
