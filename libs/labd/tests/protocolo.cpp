// Testes de unidade do protocolo local: teclas, validação de pedidos, formato da grade e o
// servidor com sessões falsas (sem Podman, sem PTY, sem libghostty-vt).
#include <algorithm>
#include "protocolo/mensagens.hpp"
#include "protocolo/servidor.hpp"
#include "protocolo/teclas.hpp"
#include "verificacao.hpp"

#include <atomic>
#include <condition_variable>
#include <deque>
#include <mutex>
#include <thread>
#include <memory>
#include <string>
#include <utility>

namespace {

using namespace std::chrono_literals;
using th::protocolo::bytesDaTecla;
using th::protocolo::interpretarPedido;
using th::protocolo::Modificadores;
using th::protocolo::TipoPedido;
using th::teste::conferir;
using th::teste::lanca;

bool contem(const std::string& texto, std::string_view trecho) {
    return texto.find(trecho) != std::string::npos;
}

void teclas() {
    conferir(bytesDaTecla("Enter", {}) == "\r", "Enter");
    conferir(bytesDaTecla("Backspace", {}) == "\x7f", "Backspace");
    conferir(bytesDaTecla("Up", {}) == "\x1b[A", "seta para cima");
    conferir(bytesDaTecla("c", {true, false, false}) == "\x03", "Ctrl+C");
    conferir(bytesDaTecla("_", {true, false, false}) == "\x1f" && bytesDaTecla("/", {true, false, false}) == "\x1f",
             "Ctrl+_ e Ctrl+/: desfazer do Readline");
    conferir(bytesDaTecla("Space", {true, false, false}) == std::string(1, '\0'), "Ctrl+Espaço: NUL (marca)");
    conferir(bytesDaTecla("\\", {true, false, false}) == "\x1c" && bytesDaTecla("]", {true, false, false}) == "\x1d",
             "Ctrl+\\ e Ctrl+]");
    conferir(!bytesDaTecla("_", {}).has_value(), "símbolo sem Ctrl vai como texto, não como tecla");
    conferir(bytesDaTecla("d", {true, false, false}) == "\x04", "Ctrl+D");
    conferir(bytesDaTecla("z", {true, false, false}) == "\x1a", "Ctrl+Z");
    conferir(bytesDaTecla("Right", {true, false, false}) == "\x1b[1;5C", "Ctrl+seta");
    conferir(bytesDaTecla("Delete", {false, false, true}) == "\x1b[3;2~", "Shift+Delete");
    conferir(bytesDaTecla("Tab", {false, false, true}) == "\x1b[Z", "Shift+Tab");
    conferir(bytesDaTecla("b", {false, true, false}) == "\x1b" "b", "Alt+b");
    conferir(bytesDaTecla("F5", {}) == "\x1b[15~", "F5");
    conferir(!bytesDaTecla("Explodir", {}).has_value(), "tecla desconhecida");
    conferir(th::protocolo::textoSeguro("ls\n") == "ls\r", "quebra de linha vira Enter");
    conferir(th::protocolo::textoSeguro("a\r\nb") == "a\rb", "CRLF vira um Enter");
    conferir(th::protocolo::textoSeguro("x\x1b[31my\x07") == "x[31my", "ESC e BEL descartados ao colar");
    conferir(th::protocolo::textoSeguro("pinguim 🐧") == "pinguim 🐧", "UTF-8 preservado");
}

void pedidos() {
    const auto ola = interpretarPedido(R"({"tipo":"ola","versao":1})");
    conferir(ola.tipo == TipoPedido::Ola && ola.versao == 1, "ola");
    const auto abrir = interpretarPedido(R"({"tipo":"abrir_sessao","missao":"treino","colunas":80,"linhas":24})");
    conferir(abrir.missao == "treino" && abrir.tamanho.colunas == 80, "abrir_sessao");
    const auto tecla = interpretarPedido(R"({"tipo":"teclar","sessao":1,"tecla":"c","modificadores":["ctrl"]})");
    conferir(tecla.tecla == "c" && tecla.modificadores.ctrl && tecla.sessao == 1, "teclar com modificador");
    const auto texto = interpretarPedido(R"({"tipo":"teclar","sessao":1,"texto":"ls"})");
    conferir(texto.texto == "ls", "teclar texto");
    const auto sobe = interpretarPedido(R"({"tipo":"rolar","sessao":1,"linhas":-3})");
    conferir(sobe.tipo == TipoPedido::Rolar && sobe.linhas == -3 && !sobe.fim, "rolar para cima");
    conferir(interpretarPedido(R"({"tipo":"rolar","sessao":1,"fim":true})").fim, "rolar ao fim");

    using th::protocolo::ErroProtocolo;
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido("isto não é json"); }), "JSON inválido");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido("[1,2]"); }), "não objeto");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido(R"({"tipo":"rm"})"); }), "tipo desconhecido");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido(R"({"tipo":"teclar","sessao":1})"); }),
             "teclar sem texto nem tecla");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido(R"({"tipo":"teclar","texto":"x"})"); }),
             "pedido sem sessão");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido(R"({"tipo":"redimensionar","sessao":1,"colunas":0,"linhas":5})"); }),
             "tamanho inválido");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido(R"({"tipo":"abrir_sessao","missao":7,"colunas":80,"linhas":24})"); }),
             "missão não textual");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido(std::string(70 * 1024, ' ')); }), "linha grande demais");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido(R"({"tipo":"rolar","sessao":1})"); }), "rolar sem nada");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido(R"({"tipo":"rolar","sessao":1,"linhas":-1,"fim":true})"); }),
             "rolar com linhas e fim");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido(R"({"tipo":"rolar","sessao":1,"linhas":-99999})"); }),
             "rolar além do limite");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido(R"({"tipo":"rolar","sessao":1,"linhas":"-3"})"); }),
             "rolar com texto");
    conferir(lanca<ErroProtocolo>([] { (void)interpretarPedido(R"({"tipo":"rolar","sessao":1,"linhas":1.5})"); }),
             "rolar com fração");
    // O frontend não escolhe usuário, imagem nem comando: campos extras são ignorados.
    const auto extra = interpretarPedido(R"({"tipo":"abrir_sessao","missao":"treino","colunas":80,"linhas":24,"usuario":"root"})");
    conferir(extra.missao == "treino", "campos extras ignorados");
}

th::nucleo::Grade gradeExemplo() {
    th::nucleo::Grade g;
    g.tamanho = {10, 2};
    g.linhas.assign(2, std::vector<th::nucleo::Celula>(10));
    for (int i = 0; i < 2; ++i) {
        g.linhas[0][static_cast<std::size_t>(i)].texto = std::string(1, "ok"[i]);
        g.linhas[0][static_cast<std::size_t>(i)].estilo = th::nucleo::negrito;
        g.linhas[0][static_cast<std::size_t>(i)].frente = {0, 255, 0, false};
    }
    g.linhas[0][3].texto = "🐧";
    g.linhas[0][3].largura = 2;
    g.linhas[0][4].largura = 0;
    g.linhas[1][0].texto = "$";
    g.cursor = {2, 1, true};
    return g;
}

void grade() {
    const std::string m = th::protocolo::mensagemGrade(7, 3, gradeExemplo());
    conferir(contem(m, R"("tipo":"grade")") && contem(m, R"("sessao":7)") && contem(m, R"("revisao":3)"), "cabeçalho");
    conferir(contem(m, R"({"c":0,"e":1,"f":"#00ff00","t":"ok"})"), "trecho com estilo e cor juntando células");
    conferir(contem(m, R"({"c":3,"l":2,"t":"🐧"})"), "caractere largo com largura 2");
    conferir(contem(m, R"([{"c":0,"t":"$"}])"), "segunda linha");
    conferir(contem(m, R"("cursor":{"coluna":2,"linha":1,"visivel":true})"), "cursor");
    th::nucleo::Grade invalida = gradeExemplo();
    invalida.linhas[1][0].texto = "\xff\xfe";
    conferir(contem(th::protocolo::mensagemGrade(1, 1, invalida), "\xef\xbf\xbd"), "UTF-8 inválido vira U+FFFD");
}

void gradeIncremental() {
    th::nucleo::Grade base;
    base.tamanho = {20, 6};
    base.linhas.assign(6, std::vector<th::nucleo::Celula>(20));
    for (std::size_t i = 0; i < 6; ++i) {
        base.linhas[i][0].texto = "L";
        base.linhas[i][1].texto = std::to_string(i);
    }
    const std::string completa = th::protocolo::mensagemGrade(7, 1, base);
    th::nucleo::Grade umaLinha = base;
    umaLinha.linhas[5][2].texto = "!";
    umaLinha.cursor = {3, 5, true};
    const std::string delta = th::protocolo::mensagemGradeIncremental(7, 2, umaLinha, base);
    conferir(contem(delta, R"("alteradas":[{"i":5)") && !contem(delta, R"("conteudo")"),
             "uma linha alterada envia apenas alteradas");
    conferir(delta.size() < completa.size(), "grade incremental é menor que a completa");
    th::nucleo::Grade soCursor = umaLinha;
    soCursor.cursor = {4, 5, true};
    conferir(contem(th::protocolo::mensagemGradeIncremental(7, 3, soCursor, umaLinha), R"("alteradas":[])"),
             "só cursor alterado envia alteradas vazio");
    th::nucleo::Grade metade = base;
    for (std::size_t i = 0; i < 3; ++i) {
        metade.linhas[i][2].texto = "*";
    }
    conferir(contem(th::protocolo::mensagemGradeIncremental(7, 4, metade, base), R"("conteudo")"),
             "metade ou mais das linhas alteradas cai para grade completa");
    th::nucleo::Grade outroTamanho = base;
    outroTamanho.tamanho = {20, 4};
    outroTamanho.linhas.resize(4);
    conferir(contem(th::protocolo::mensagemGradeIncremental(7, 5, outroTamanho, base), R"("conteudo")"),
             "mudança de dimensão envia grade completa");
}

// --- servidor com sessões falsas ---

struct Mundo {
    std::deque<std::string> saida;
    std::string recebido;
    bool encerrado = false;
};

class CanalFalso final : public th::nucleo::CanalTerminal {
public:
    explicit CanalFalso(Mundo& m) : m_(m) {}
    void escrever(std::string_view b) override { m_.recebido += b; }
    std::string ler(std::chrono::milliseconds) override {
        if (m_.saida.empty()) {
            return {};
        }
        auto s = m_.saida.front();
        m_.saida.pop_front();
        return s;
    }
    void redimensionar(th::nucleo::TamanhoTerminal) override {}
    bool ativo() override { return !m_.encerrado; }
    std::optional<int> codigoSaida() override { return m_.encerrado ? std::optional(0) : std::nullopt; }
    int encerrar() override {
        m_.encerrado = true;
        return 0;
    }

private:
    Mundo& m_;
};

class EmuladorTexto final : public th::nucleo::EmuladorTerminal {
public:
    void alimentar(std::string_view b) override { texto_ += b; }
    void redimensionar(th::nucleo::TamanhoTerminal t) override { t_ = t; }
    // Histórico falso de 100 linhas acima da tela.
    bool rolar(std::int32_t linhas) override {
        const int nova = std::clamp(acima_ - linhas, 0, 100);
        return std::exchange(acima_, nova) != nova;
    }
    bool rolarParaFim() override { return std::exchange(acima_, 0) != 0; }
    th::nucleo::Rolagem rolagem() override {
        return {100u + t_.linhas, static_cast<std::uint64_t>(100 - acima_), t_.linhas};
    }
    th::nucleo::Grade grade() override {
        th::nucleo::Grade g;
        g.tamanho = t_;
        g.rolagem = rolagem();
        g.linhas.assign(t_.linhas, std::vector<th::nucleo::Celula>(t_.colunas));
        for (std::size_t i = 0; i < texto_.size() && i < t_.colunas; ++i) {
            g.linhas[0][i].texto = std::string(1, texto_[i]);
        }
        return g;
    }
    std::string respostas() override { return {}; }
    th::nucleo::ResultadoBusca buscar(std::string_view termo, bool) override {
        if (termo.empty() || texto_.find(termo) == std::string::npos) {
            return {};
        }
        return {100, static_cast<std::uint16_t>(texto_.find(termo)), static_cast<std::uint16_t>(termo.size()), 1, 1};
    }
    std::string codificarColagem(std::string texto) override { return texto; }

private:
    std::string texto_;
    th::nucleo::TamanhoTerminal t_;
    int acima_ = 0;
};

class AbridorFalso final : public th::protocolo::AbridorDeSessoes {
public:
    explicit AbridorFalso(Mundo& m) : m_(m) {}
    std::unique_ptr<th::sessao::SessaoTerminal> abrir(const std::string& missao, th::nucleo::TamanhoTerminal t, std::string_view) override {
        if (missao != "treino" && missao != "porta") {
            throw std::invalid_argument("missão desconhecida");
        }
        return std::make_unique<th::sessao::SessaoTerminal>(std::make_unique<CanalFalso>(m_),
                                                            std::make_unique<EmuladorTexto>(), t);
    }
    th::protocolo::ContextoMissao contexto(const std::string& missao, std::string_view terminal) override {
        if (missao == "porta") {
            return {"oficina", "Porta", {"porta lê", "visitante não"}, true, {"olhe com ls -l"}};
        }
        return {"antarctica", "Primeiro contato", {"whoami", "ls"}, false, {}, std::string(terminal), "penguin", "Edição"};
    }
    th::protocolo::EstadoMissao validar(const std::string& missao) override {
        if (missao != "treino" && missao != "porta") {
            throw std::invalid_argument("missão desconhecida");
        }
        ++validacoes;
        std::unique_lock trava(mutex_);
        liberado_.wait(trava, [this] { return !segurar_; }); // os testes seguram para simular podman lento
        return {{true, false}, false};
    }
    void segurar(bool sim) {
        {
            std::lock_guard trava(mutex_);
            segurar_ = sim;
        }
        liberado_.notify_all();
    }
    void reiniciar(const std::string& missao) override { reiniciadas.push_back(missao); }

    std::vector<std::string> reiniciadas;
    std::atomic<int> validacoes{0};

private:
    Mundo& m_;
    std::mutex mutex_;
    std::condition_variable liberado_;
    bool segurar_ = false;
};

// Bombeia até a validação em andamento devolver alguma coisa (ou desistir em 2 s).
std::vector<std::string> esperarValidacao(th::protocolo::Servidor& s) {
    for (int i = 0; i < 200; ++i) {
        auto saida = s.bombear(0ms);
        if (!saida.empty()) {
            return saida;
        }
        std::this_thread::sleep_for(10ms);
    }
    return {};
}

std::string uma(const std::vector<std::string>& v) {
    return v.size() == 1 ? v.front() : "<" + std::to_string(v.size()) + " mensagens>";
}

void servidor() {
    Mundo mundo;
    AbridorFalso abridor(mundo);
    th::protocolo::Servidor s(abridor, "0.1.0");
    conferir(contem(uma(s.receber(R"({"tipo":"abrir_sessao","missao":"treino","colunas":20,"linhas":3})")),
                    "comece com ola"),
             "exige ola antes de tudo");
    conferir(contem(uma(s.receber(R"({"tipo":"ola","versao":99})")), "versão"), "versão incompatível recusada");
    conferir(contem(uma(s.receber(R"({"tipo":"ola","versao":1})")), R"("labd":"0.1.0")"), "ola respondido");

    const auto aberta = s.receber(R"({"tipo":"abrir_sessao","missao":"treino","colunas":20,"linhas":3})");
    conferir(aberta.size() == 2 && contem(aberta[0], R"("tipo":"sessao_aberta")") && contem(aberta[0], "antarctica"),
             "sessão aberta com host");
    conferir(contem(aberta[0], R"("titulo":"Primeiro contato")") && contem(aberta[0], R"("objetivos":["whoami","ls"])"),
             "sessão aberta com título e objetivos da missão");
    conferir(contem(aberta[1], R"("tipo":"grade")"), "grade inicial enviada");
    conferir(contem(uma(s.receber(R"({"tipo":"abrir_sessao","missao":"root","colunas":20,"linhas":3})")),
                    "missão desconhecida"),
             "missão desconhecida vira erro");

    conferir(s.bombear(0ms).empty(), "sem saída, sem grade");
    mundo.saida.push_back("$ ");
    const auto g = s.bombear(0ms);
    conferir(g.size() == 1 && contem(g[0], R"("t":"$ ")"), "saída nova vira grade");

    conferir(s.receber(R"({"tipo":"teclar","sessao":1,"texto":"ls"})").empty(), "teclar não responde");
    s.receber(R"({"tipo":"teclar","sessao":1,"tecla":"Enter"})");
    s.receber(R"({"tipo":"colar","sessao":1,"texto":"echo oi\n\u001b[2J"})");
    conferir(mundo.recebido == "ls\recho oi\r[2J", "teclas e colagem chegam seguras ao processo");
    conferir(contem(uma(s.receber(R"({"tipo":"teclar","sessao":9,"texto":"x"})")), "sessão desconhecida"),
             "sessão inexistente vira erro");

    conferir(s.receber(R"({"tipo":"rolar","sessao":1,"linhas":-10})").empty(), "rolar não responde na hora");
    const auto rolada = s.bombear(0ms);
    conferir(rolada.size() == 1 && contem(rolada[0], R"("rolagem":{"deslocamento":90,"total":103,"visivel":3})"),
             "rolar manda a grade com a posição no histórico");
    s.receber(R"({"tipo":"rolar","sessao":1,"linhas":5})");
    conferir(s.bombear(0ms).size() == 1, "descer também redesenha");
    s.receber(R"({"tipo":"rolar","sessao":1,"fim":true})");
    conferir(contem(uma(s.bombear(0ms)), R"("deslocamento":100)"), "fim volta ao fim");
    s.receber(R"({"tipo":"rolar","sessao":1,"linhas":3})");
    conferir(s.bombear(0ms).empty(), "no fim, descer não manda grade");
    s.receber(R"({"tipo":"rolar","sessao":1,"linhas":-4})");
    s.bombear(0ms);
    s.receber(R"({"tipo":"teclar","sessao":1,"texto":"q"})");
    conferir(contem(uma(s.bombear(0ms)), R"("deslocamento":100)"), "digitar volta ao fim");
    mundo.recebido.clear();

    s.receber(R"({"tipo":"ocultar","sessao":1})");
    mundo.saida.push_back("oculto");
    conferir(s.bombear(0ms).empty(), "sessão oculta não manda grade");
    conferir(contem(uma(s.receber(R"({"tipo":"mostrar","sessao":1})")), "oculto"), "mostrar manda a grade atual");

    mundo.saida.push_back("ERRO no radio");
    s.bombear(0ms);
    const std::string busca = uma(s.receber(R"({"tipo":"buscar","sessao":1,"texto":"ERRO"})"));
    conferir(contem(busca, R"("tipo":"busca")") && !contem(busca, R"("linha":-1)") && contem(busca, R"("texto":"ERRO")") && contem(busca, R"("indice":1)"),
             "buscar acha no histórico: " + busca);
    conferir(contem(uma(s.receber(R"({"tipo":"buscar","sessao":1,"texto":"pinguim","para_cima":false})")),
                    R"("linha":-1)"),
             "buscar sem ocorrência devolve linha -1");
    const std::string trecho = uma(s.receber(R"({"tipo":"trecho","sessao":1,"de":0,"ate":2})"));
    conferir(contem(trecho, R"("tipo":"trecho")") && contem(trecho, R"("de":0)") && contem(trecho, "ERRO no radi"),
             "trecho manda o texto do histórico: " + trecho.substr(0, 120));
    conferir(contem(uma(s.receber(R"({"tipo":"buscar","sessao":1,"texto":")" + std::string(300, 'a') + R"("})")), "erro"),
             "termo de busca grande demais é recusado");
    s.bombear(0ms);

    conferir(contem(uma(s.receber(R"({"tipo":"fechar","sessao":1})")), "sessao_encerrada"), "fechar encerra");
    conferir(s.sessoes() == 0 && mundo.encerrado, "processo encerrado ao fechar");
}

void terminalIdentificado() {
    Mundo mundo;
    AbridorFalso abridor(mundo);
    th::protocolo::Servidor s(abridor, "0.1.0");
    s.receber(R"({"tipo":"ola","versao":1})");
    const std::string abrir = R"({"tipo":"abrir_sessao","missao":"treino","terminal":"pc-edicao","colunas":20,"linhas":3})";
    const auto aberta = s.receber(abrir);
    conferir(aberta.size() == 2 && contem(aberta[0], R"("terminal":"pc-edicao")") &&
                 contem(aberta[0], R"("missao":"treino")") && contem(aberta[0], R"("usuario":"penguin")"),
             "contexto distingue a missão, o terminal físico e a conta");
    const auto duplicada = uma(s.receber(abrir));
    conferir(contem(duplicada, "já tem uma sessão") && contem(duplicada, R"("terminal":"pc-edicao")"),
             "sessão duplicada é recusada com a identidade de destino");
    const auto outra = s.receber(R"({"tipo":"abrir_sessao","missao":"treino","terminal":"pc-revisao","colunas":20,"linhas":3})");
    conferir(outra.size() == 2 && contem(outra[0], R"("terminal":"pc-revisao")") && s.sessoes() == 2,
             "dois PCs podem ter PTYs distintos dentro da mesma missão");
}

void validarEReiniciar() {
    Mundo mundo;
    AbridorFalso abridor(mundo);
    th::protocolo::Servidor s(abridor, "0.1.0");
    s.receber(R"({"tipo":"ola","versao":1})");
    const auto aberta = s.receber(R"({"tipo":"abrir_sessao","missao":"treino","colunas":20,"linhas":3})");
    conferir(contem(aberta[0], R"("validavel":false)") && contem(aberta[0], R"("dicas":[])"), "treino não é validável");
    const auto porta = s.receber(R"({"tipo":"abrir_sessao","missao":"porta","colunas":20,"linhas":3})");
    conferir(contem(porta[0], R"("dicas":["olhe com ls -l"])") && contem(porta[0], R"("validavel":true)"),
             "sessao_aberta traz as dicas da missão");
    s.receber(R"({"tipo":"fechar","sessao":2})");
    mundo.encerrado = false; // o falso é um processo só: a sessão 1 continua viva
    conferir(s.receber(R"({"tipo":"validar","missao":"treino"})").empty(), "validar não prende a resposta");
    const auto validacao = uma(esperarValidacao(s));
    conferir(contem(validacao, R"("tipo":"validacao")") && contem(validacao, R"("objetivos":[true,false])") &&
                 contem(validacao, R"("completa":false)") && contem(validacao, R"("missao":"treino")"),
             "validar devolve um resultado por objetivo");
    conferir(contem(uma(s.receber(R"({"tipo":"validar"})")), "missao"), "validar sem missão vira erro");
    s.receber(R"({"tipo":"validar","missao":"root"})");
    conferir(contem(uma(esperarValidacao(s)), "missão desconhecida"), "validar missão desconhecida vira erro");
    const auto reiniciada = s.receber(R"({"tipo":"reiniciar","missao":"treino"})");
    conferir(reiniciada.size() == 2 && contem(reiniciada[0], "sessao_encerrada") &&
                 contem(reiniciada[1], R"({"missao":"treino","tipo":"missao_reiniciada"})"),
             "reiniciar fecha a sessão da missão e avisa");
    conferir(s.sessoes() == 0 && mundo.encerrado && abridor.reiniciadas == std::vector<std::string>{"treino"},
             "laboratório reiniciado depois de fechar a sessão");
}

// Uma validação lenta (vários podman exec) não congela o terminal, e pedidos que chegam no meio
// viram uma só conferência a mais, do estado mais recente.
void validacaoEmSegundoPlano() {
    Mundo mundo;
    AbridorFalso abridor(mundo);
    th::protocolo::Servidor s(abridor, "0.1.0");
    s.receber(R"({"tipo":"ola","versao":1})");
    s.receber(R"({"tipo":"abrir_sessao","missao":"porta","colunas":20,"linhas":3})");
    abridor.segurar(true);
    s.receber(R"({"tipo":"validar","missao":"porta"})");
    s.receber(R"({"tipo":"validar","missao":"porta"})");
    s.receber(R"({"tipo":"validar","missao":"porta"})");
    conferir(s.validando(), "validação em andamento");
    s.receber(R"({"tipo":"teclar","sessao":1,"texto":"ls"})");
    mundo.saida.push_back("$ ls");
    const auto durante = s.bombear(0ms);
    conferir(durante.size() == 1 && contem(durante[0], R"("tipo":"grade")"), "o terminal segue respondendo durante a validação");
    conferir(mundo.recebido == "ls", "e as teclas chegam ao shell");
    abridor.segurar(false);
    conferir(contem(uma(esperarValidacao(s)), R"("revisao":1)"), "a primeira validação recebe a revisão 1");
    conferir(contem(uma(esperarValidacao(s)), R"("revisao":2)"), "a conferência aglutinada recebe a revisão 2");
    for (int i = 0; i < 20 && s.validando(); ++i) {
        s.bombear(0ms);
        std::this_thread::sleep_for(10ms);
    }
    conferir(!s.validando() && abridor.validacoes == 2, "só duas conferências para três pedidos");
    abridor.segurar(true);
    s.receber(R"({"tipo":"validar","missao":"porta"})");
    std::thread soltar([&abridor] {
        std::this_thread::sleep_for(50ms);
        abridor.segurar(false);
    });
    const auto reiniciada = s.receber(R"({"tipo":"reiniciar","missao":"porta"})");
    soltar.join();
    conferir(reiniciada.size() == 2 && !s.validando(), "reiniciar espera a validação e descarta o resultado antigo");
    conferir(s.bombear(0ms).empty(), "nenhum resultado velho depois de reiniciar");
    s.receber(R"({"tipo":"validar","missao":"porta"})");
    conferir(contem(uma(esperarValidacao(s)), R"("revisao":3)"), "a revisão continua a avançar depois do reinício da missão");
}

void validacaoRespeitaSessao() {
    Mundo mundo;
    AbridorFalso abridor(mundo);
    th::protocolo::Servidor s(abridor, "0.1.0");
    s.receber(R"({"tipo":"ola","versao":1})");
    const std::string abrir = R"({"tipo":"abrir_sessao","missao":"porta","colunas":20,"linhas":3})";
    s.receber(abrir);
    conferir(contem(uma(s.receber(R"({"tipo":"validar","missao":"treino","sessao":1})")), "não pertence"),
             "uma sessão não valida outra missão");
    abridor.segurar(true);
    s.receber(R"({"tipo":"validar","missao":"porta","sessao":1})");
    s.receber(R"({"tipo":"fechar","sessao":1})");
    mundo.encerrado = false;
    s.receber(abrir);
    s.receber(R"({"tipo":"validar","missao":"porta","sessao":2})");
    abridor.segurar(false);
    const auto resposta = uma(esperarValidacao(s));
    conferir(contem(resposta, R"("tipo":"validacao")") && contem(resposta, R"("sessao":2)"),
             "só a sessão atual recebe a validação da missão reaberta");
}


void processoQueTermina() {
    Mundo mundo;
    AbridorFalso abridor(mundo);
    th::protocolo::Servidor s(abridor, "0.1.0");
    s.receber(R"({"tipo":"ola","versao":1})");
    s.receber(R"({"tipo":"abrir_sessao","missao":"treino","colunas":20,"linhas":3})");
    mundo.encerrado = true; // o jogador digitou exit
    const auto avisos = s.bombear(0ms);
    conferir(avisos.size() == 1 && contem(avisos[0], "sessao_encerrada"), "fim do processo avisado");
    conferir(s.sessoes() == 0, "sessão removida");
    for (int i = 0; i < 4; ++i) {
        s.receber(R"({"tipo":"abrir_sessao","missao":"treino","colunas":20,"linhas":3})");
    }
    conferir(contem(uma(s.receber(R"({"tipo":"abrir_sessao","missao":"treino","colunas":20,"linhas":3})")),
                    "sessões demais"),
             "limite de sessões");
}

} // namespace

// Payloads hostis ou malformados (Ciclo A): cada um vira uma resposta de erro, nada lança, nada trava e
// o servidor continua atendendo. A missão é sempre procurada numa tabela embutida, então um nome com
// "../" ou bytes estranhos é só uma missão desconhecida, nunca um caminho.
void payloadsHostis() {
    Mundo mundo;
    AbridorFalso abridor(mundo);
    th::protocolo::Servidor s(abridor, "0.1.0");
    (void)s.receber(R"({"tipo":"ola","versao":1})");
    const std::string profundo = std::string(30000, '[') + std::string(30000, ']');
    const std::vector<std::string> hostis{
        "", "null", "[]", "42", "\"ola\"", "{", "}", "{\"tipo\":1}", "{\"tipo\":null}", "{\"tipo\":[\"ola\"]}",
        R"({"tipo":"desconhecido"})",
        R"({"tipo":"teclar","sessao":-1,"texto":"x"})",
        R"({"tipo":"teclar","sessao":1e30,"texto":"x"})",
        R"({"tipo":"teclar","sessao":"1","texto":"x"})",
        R"({"tipo":"teclar","sessao":1,"texto":42})",
        R"({"tipo":"colar","sessao":1,"texto":")" + std::string(th::protocolo::maximoTexto + 1, 'a') + R"("})",
        R"({"tipo":"abrir_sessao","missao":"../../etc/passwd","colunas":80,"linhas":24})",
        R"({"tipo":"abrir_sessao","missao":"treino\u0000","colunas":80,"linhas":24})",
        R"({"tipo":"abrir_sessao","missao":"treino","colunas":0,"linhas":24})",
        R"({"tipo":"abrir_sessao","missao":"treino","colunas":70000,"linhas":24})",
        R"({"tipo":"abrir_sessao","missao":"treino","colunas":80,"linhas":-1})",
        R"({"tipo":"abrir_sessao","missao":{"$ne":""},"colunas":80,"linhas":24})",
        R"({"tipo":"rolar","sessao":1,"linhas":1000000000})",
        R"({"tipo":"validar","missao":"\ud800"})",
        "{\"tipo\":\"validar\",\"missao\":\"\xff\xfe\"}",
        profundo,
        R"({"tipo":"ola","extra":)" + profundo + "}",
        std::string(th::protocolo::maximoLinha + 1, ' '),
    };
    for (const std::string& linha : hostis) {
        std::vector<std::string> resposta;
        const bool lancou = th::teste::lanca<std::exception>([&] { resposta = s.receber(linha); });
        const std::string amostra = linha.substr(0, 60);
        conferir(!lancou, "payload hostil não lança: " + amostra);
        conferir(resposta.size() == 1 && contem(resposta[0], R"("tipo":"erro")"), "payload hostil vira erro: " + amostra);
    }
    conferir(s.sessoes() == 0, "nenhum payload hostil abriu sessão");
    const auto depois = s.receber(R"({"tipo":"abrir_sessao","missao":"treino","colunas":20,"linhas":3})");
    conferir(!depois.empty() && contem(depois[0], "sessao_aberta"), "o servidor segue atendendo depois dos payloads hostis");
}

int main() {
    teclas();
    pedidos();
    grade();
    gradeIncremental();
    servidor();
    terminalIdentificado();
    validarEReiniciar();
    validacaoEmSegundoPlano();
    validacaoRespeitaSessao();
    processoQueTermina();
    payloadsHostis();
    return th::teste::encerrar("protocolo");
}
