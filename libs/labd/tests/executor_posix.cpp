// Testes do adaptador POSIX contra processos reais do sistema operacional.
#include "processo/ambiente.hpp"
#include "processo/executor_posix.hpp"
#include "processo/trava_campanha.hpp"
#include "verificacao.hpp"

#include <chrono>
#include <string>

namespace {

using namespace std::chrono_literals;
using th::nucleo::PedidoProcesso;
using th::teste::conferir;

th::nucleo::ResultadoProcesso rodar(std::vector<std::string> argumentos, std::string entrada = {},
                                    std::chrono::milliseconds prazo = 5s, std::size_t limite = 1 << 20) {
    th::processo::ExecutorPosix executor;
    PedidoProcesso pedido;
    pedido.argumentos = std::move(argumentos);
    pedido.entrada = std::move(entrada);
    pedido.prazo = prazo;
    pedido.limiteSaida = limite;
    return executor.executar(pedido);
}

void saidaECodigo() {
    const auto r = rodar({"sh", "-c", "printf 'ola'; printf 'ruim' >&2; exit 3"});
    conferir(r.codigo == 3 && r.saida == "ola" && r.erro == "ruim", "captura stdout, stderr e código");
    conferir(!r.sucesso(), "código diferente de zero não é sucesso");
    conferir(rodar({"true"}).sucesso(), "true é sucesso");
}

void semShell() {
    const auto r = rodar({"printf", "%s", "$(whoami); rm -rf /"});
    conferir(r.saida == "$(whoami); rm -rf /", "argumento chega literal, sem expansão de shell");
}

void entrada() {
    const std::string grande(300000, 'x');
    const auto r = rodar({"wc", "-c"}, grande);
    conferir(r.saida.find("300000") != std::string::npos, "stdin grande chega inteiro sem travar");
    conferir(rodar({"cat"}).saida.empty(), "sem entrada, stdin fecha e cat termina");
}

void programaInexistente() {
    const auto r = rodar({"th-programa-que-nao-existe"});
    conferir(r.codigo == 127, "programa inexistente devolve 127");
}

void prazo() {
    const auto inicio = std::chrono::steady_clock::now();
    const auto r = rodar({"sh", "-c", "sleep 30 & sleep 30"}, {}, 300ms);
    const auto gasto = std::chrono::steady_clock::now() - inicio;
    conferir(r.estourouPrazo, "prazo esgotado é marcado");
    conferir(gasto < 5s, "grupo inteiro encerrado, inclusive o neto em segundo plano");
    conferir(r.codigo == 128 + 9, "encerrado por SIGKILL");
}

void limiteDeSaida() {
    const auto r = rodar({"yes"}, {}, 5s, 10000);
    conferir(r.saidaTruncada, "saída infinita é cortada");
    conferir(r.saida.size() <= 10000, "nunca passa do limite");
    conferir(!r.estourouPrazo, "corte por limite não espera o prazo");
}

void pedidoInvalido() {
    conferir(th::teste::lanca([] { rodar({}); }), "pedido sem programa lança");
}

} // namespace

void pathSemWindows() {
    using th::processo::pathSemDiscosDoWindows;
    conferir(pathSemDiscosDoWindows("/usr/bin:/mnt/c/Windows/system32:/bin:/mnt/d:/mnt/c/Program Files/Git/cmd") ==
                 "/usr/bin:/bin",
             "tira as pastas dos discos do Windows, com ou sem espaço");
    conferir(pathSemDiscosDoWindows("/mnt/dados/bin:/mnt/c2/bin:/usr/bin") == "/mnt/dados/bin:/mnt/c2/bin:/usr/bin",
             "mantém pastas do Linux em /mnt que não são disco do Windows");
    conferir(pathSemDiscosDoWindows("/usr/local/bin:/usr/bin") == "/usr/local/bin:/usr/bin", "PATH só do Linux fica igual");
    conferir(pathSemDiscosDoWindows("") == "", "PATH vazio fica vazio");
}

int main() {
    const std::string campanha(32, 'e');
    {
        th::processo::TravaCampanha primeira(campanha);
        conferir(th::teste::lanca<std::runtime_error>([&] { th::processo::TravaCampanha segunda(campanha); }),
                 "duas instâncias não operam a mesma campanha");
        th::processo::TravaCampanha outra(std::string(32, 'f'));
    }
    th::processo::TravaCampanha reaberta(campanha);
    conferir(th::teste::lanca([] { th::processo::TravaCampanha ruim("../save"); }), "trava recusa caminhos");
    saidaECodigo();
    semShell();
    entrada();
    programaInexistente();
    prazo();
    limiteDeSaida();
    pedidoInvalido();
    pathSemWindows();
    return th::teste::encerrar("executor_posix");
}
