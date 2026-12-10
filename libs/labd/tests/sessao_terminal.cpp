// Testes de unidade da SessaoTerminal com canal e emulador falsos: conferem que bytes do processo
// chegam à tela, que respostas do terminal voltam ao processo e que o tamanho anda junto.
#include <algorithm>
#include "sessao/sessao_terminal.hpp"
#include "verificacao.hpp"

#include <deque>
#include <memory>
#include <string>
#include <utility>
#include <vector>

namespace {

using namespace std::chrono_literals;
using th::nucleo::TamanhoTerminal;
using th::teste::conferir;
using th::teste::lanca;

struct Registro {
    std::deque<std::string> saidas;  // o que o "processo" vai escrever
    std::string escrito;             // o que chegou ao processo
    std::vector<TamanhoTerminal> tamanhosCanal;
    std::vector<TamanhoTerminal> tamanhosTela;
    std::string alimentado;          // o que chegou à tela
    int vista = 0;                   // linhas acima do fim (0 = no fim), até 50
    bool encerrado = false;
};

class CanalFalso final : public th::nucleo::CanalTerminal {
public:
    explicit CanalFalso(Registro& r) : r_(r) {}
    void escrever(std::string_view bytes) override { r_.escrito += bytes; }
    std::string ler(std::chrono::milliseconds) override {
        if (r_.saidas.empty()) {
            return {};
        }
        std::string s = r_.saidas.front();
        r_.saidas.pop_front();
        return s;
    }
    void redimensionar(TamanhoTerminal t) override { r_.tamanhosCanal.push_back(t); }
    bool ativo() override { return !r_.encerrado; }
    std::optional<int> codigoSaida() override { return r_.encerrado ? std::optional(0) : std::nullopt; }
    int encerrar() override {
        r_.encerrado = true;
        return 0;
    }

private:
    Registro& r_;
};

// Responde à consulta de posição do cursor (ESC [ 6 n), como um terminal de verdade.
class EmuladorFalso final : public th::nucleo::EmuladorTerminal {
public:
    explicit EmuladorFalso(Registro& r) : r_(r) {}
    void alimentar(std::string_view bytes) override {
        r_.alimentado += bytes;
        if (bytes.find("\x1b[6n") != std::string_view::npos) {
            pendente_ += "\x1b[1;1R";
        }
    }
    void redimensionar(TamanhoTerminal t) override { r_.tamanhosTela.push_back(t); }
    bool rolar(std::int32_t linhas) override {
        const int nova = std::clamp(r_.vista - linhas, 0, 50);
        return std::exchange(r_.vista, nova) != nova;
    }
    bool rolarParaFim() override { return std::exchange(r_.vista, 0) != 0; }
    th::nucleo::Grade grade() override { return {}; }
    th::nucleo::Rolagem rolagem() override { return {80, static_cast<std::uint64_t>(50 - r_.vista), 30}; }
    std::string respostas() override { return std::exchange(pendente_, {}); }

private:
    Registro& r_;
    std::string pendente_;
};

th::sessao::SessaoTerminal criar(Registro& r) {
    return {std::make_unique<CanalFalso>(r), std::make_unique<EmuladorFalso>(r), {100, 30}};
}

void construcao() {
    Registro r;
    auto s = criar(r);
    conferir(r.tamanhosCanal.size() == 1 && r.tamanhosCanal[0] == TamanhoTerminal{100, 30}, "tamanho inicial no processo");
    conferir(r.tamanhosTela.size() == 1 && r.tamanhosTela[0] == TamanhoTerminal{100, 30}, "tamanho inicial na tela");
    conferir(lanca([&] { th::sessao::SessaoTerminal x(nullptr, std::make_unique<EmuladorFalso>(r), {80, 24}); }),
             "canal nulo recusado");
    conferir(lanca([&] { th::sessao::SessaoTerminal x(std::make_unique<CanalFalso>(r), nullptr, {80, 24}); }),
             "emulador nulo recusado");
}

void bombear() {
    Registro r;
    auto s = criar(r);
    const auto inicial = s.revisao();
    conferir(!s.bombear(0ms), "sem saída, nada muda");
    conferir(s.revisao() == inicial, "revisão parada sem saída");
    r.saidas.push_back("penguin@antarctica:~$ ");
    conferir(s.bombear(0ms), "saída muda a tela");
    conferir(r.alimentado == "penguin@antarctica:~$ ", "bytes do processo chegam à tela");
    conferir(s.revisao() == inicial + 1, "revisão avança");
    r.saidas.push_back("\x1b[6n");
    conferir(s.bombear(0ms), "consulta processada");
    conferir(r.escrito == "\x1b[1;1R", "resposta do terminal volta ao processo");
}

void teclarERedimensionar() {
    Registro r;
    auto s = criar(r);
    s.teclar("ls\r");
    conferir(r.escrito == "ls\r", "teclas chegam ao processo");
    const auto antes = s.revisao();
    s.redimensionar({120, 40});
    conferir(r.tamanhosCanal.back() == TamanhoTerminal{120, 40} && r.tamanhosTela.back() == TamanhoTerminal{120, 40},
             "processo e tela redimensionados juntos");
    conferir(s.tamanho() == TamanhoTerminal{120, 40} && s.revisao() > antes, "tamanho e revisão atualizados");
    conferir(lanca([&] { s.redimensionar({1, 1}); }), "tamanho inválido recusado");
    conferir(s.tamanho() == TamanhoTerminal{120, 40}, "tamanho inválido não altera a sessão");
    conferir(s.ativa(), "sessão ativa");
    conferir(s.encerrar() == 0 && !s.ativa(), "encerrar termina o processo");
}

void rolar() {
    Registro r;
    auto s = criar(r);
    const auto inicial = s.revisao();
    conferir(!s.rolar(5), "no fim, descer não muda nada");
    conferir(s.revisao() == inicial, "revisão parada sem mudança");
    conferir(s.rolar(-10) && r.vista == 10, "subir no histórico");
    conferir(s.revisao() == inicial + 1, "rolar avança a revisão");
    conferir(s.rolar(-100) && r.vista == 50 && !s.rolar(-1), "para no topo do histórico");
    s.teclar("x");
    conferir(r.vista == 0 && r.escrito == "x", "digitar volta ao fim");
    conferir(s.revisao() == inicial + 3, "volta ao fim avança a revisão");
    conferir(!s.rolarParaFim(), "já no fim");
}

// Emulador com histórico de verdade: linhas de texto, vista de `visivel` linhas e a opção de pular
// para o fim a cada saída (como um terminal que não segura a vista).
class EmuladorDeLinhas final : public th::nucleo::EmuladorTerminal {
public:
    EmuladorDeLinhas(std::vector<std::string> linhas, bool pulaParaOFim) : linhas_(std::move(linhas)), pula_(pulaParaOFim) {
        deslocamento_ = maximo();
    }
    void alimentar(std::string_view bytes) override {
        std::string atual;
        for (const char c : bytes) {
            if (c == '\n') {
                linhas_.push_back(std::exchange(atual, {}));
            } else {
                atual += c;
            }
        }
        if (pula_) {
            deslocamento_ = maximo();
        }
    }
    void redimensionar(TamanhoTerminal) override {}
    bool rolar(std::int32_t linhas) override {
        const auto novo = static_cast<std::uint64_t>(std::clamp<std::int64_t>(static_cast<std::int64_t>(deslocamento_) + linhas, 0,
                                                                               static_cast<std::int64_t>(maximo())));
        ++rolagens;
        return std::exchange(deslocamento_, novo) != novo;
    }
    bool rolarParaFim() override { return std::exchange(deslocamento_, maximo()) != maximo(); }
    th::nucleo::Grade grade() override {
        ++grades;
        th::nucleo::Grade g;
        g.tamanho = {20, static_cast<std::uint16_t>(visivel)};
        g.rolagem = rolagem();
        for (std::uint64_t i = deslocamento_; i < deslocamento_ + visivel && i < linhas_.size(); ++i) {
            auto& linha = g.linhas.emplace_back(20);
            for (std::size_t c = 0; c < linhas_[i].size() && c < 20; ++c) {
                linha[c].texto = std::string(1, linhas_[i][c]);
            }
        }
        return g;
    }
    th::nucleo::Rolagem rolagem() override { return {linhas_.size(), deslocamento_, visivel}; }
    std::string respostas() override { return {}; }

    static constexpr std::uint64_t visivel = 4;
    int grades = 0;
    int rolagens = 0;

private:
    std::uint64_t maximo() const { return linhas_.size() > visivel ? linhas_.size() - visivel : 0; }
    std::vector<std::string> linhas_;
    bool pula_;
    std::uint64_t deslocamento_ = 0;
};

std::vector<std::string> numeradas(int quantas) {
    std::vector<std::string> linhas;
    for (int i = 0; i < quantas; ++i) {
        linhas.push_back("linha " + std::to_string(i) + (i % 7 == 3 ? " ERRO disco" : ""));
    }
    return linhas;
}

// Saída nova não arrasta para o fim quem está lendo o histórico.
void vistaSeguraComSaidaNova() {
    Registro r;
    auto emulador = std::make_unique<EmuladorDeLinhas>(numeradas(30), true);
    auto* e = emulador.get();
    th::sessao::SessaoTerminal s(std::make_unique<CanalFalso>(r), std::move(emulador), {20, 4});
    conferir(s.rolar(-10), "sobe no histórico");
    const auto lendo = e->rolagem().deslocamento;
    r.saidas.push_back("nova 1\nnova 2\n");
    conferir(s.bombear(0ms), "saída nova chega");
    conferir(e->rolagem().deslocamento == lendo && !e->rolagem().noFim(), "a vista fica onde o jogador lia");
    s.rolarParaFim();
    r.saidas.push_back("nova 3\n");
    s.bombear(0ms);
    conferir(e->rolagem().noFim(), "no fim, a vista acompanha a saída");
}

void buscaNoHistorico() {
    Registro r;
    auto emulador = std::make_unique<EmuladorDeLinhas>(numeradas(40), false);
    auto* e = emulador.get();
    th::sessao::SessaoTerminal s(std::make_unique<CanalFalso>(r), std::move(emulador), {20, 4});
    const auto fim = e->rolagem().deslocamento;
    auto achada = s.buscar("erro", {-1, -1}, true);
    conferir(achada.linha == 38 && achada.coluna == 9 && achada.comprimento == 4, "acha a ocorrência mais recente, sem diferenciar maiúsculas");
    conferir(achada.total == 6 && achada.indice == 6, "conta todas as ocorrências (" + std::to_string(achada.total) + ")");
    conferir(e->rolagem().deslocamento == fim, "ocorrência visível: a vista não se mexe");
    achada = s.buscar("erro", {achada.linha, -1}, true);
    conferir(achada.linha == 31, "anterior");
    conferir(e->rolagem().deslocamento <= 31 && 31 < e->rolagem().deslocamento + 4, "a vista vai até a ocorrência");
    achada = s.buscar("ERRO", {3, -1}, true);
    conferir(achada.linha == 38, "dá a volta pelo fim");
    achada = s.buscar("erro", {38, -1}, false);
    conferir(achada.linha == 3, "para baixo, dá a volta pelo topo");
    conferir(s.buscar("pinguim", {-1, -1}, true).linha == -1 && s.buscar("", {-1, -1}, true).linha == -1, "sem ocorrência ou sem termo");
    const int grades = e->grades;
    (void)s.buscar("erro", {-1, -1}, false);
    conferir(e->grades == grades, "histórico guardado enquanto a tela não muda");
    r.saidas.push_back("mais ERRO\n");
    s.bombear(0ms);
    conferir(s.buscar("erro", {-1, -1}, true).total == 7, "saída nova entra na busca");
}

void buscaNaMesmaLinha() {
    using th::sessao::LinhaDeTexto;
    const std::vector<LinhaDeTexto> linhas{{"ab ab", {0, 1, 2, 3, 4}}, {"x ab", {0, 1, 2, 3}}};
    auto o = th::sessao::procurar(linhas, "ab", {1, 2}, true);
    conferir(o.linha == 0 && o.coluna == 3 && o.indice == 2, "para cima, a ocorrência anterior na ordem de leitura");
    o = th::sessao::procurar(linhas, "ab", {0, 3}, true);
    conferir(o.linha == 0 && o.coluna == 0 && o.indice == 1, "duas ocorrências na mesma linha não se pulam");
    o = th::sessao::procurar(linhas, "ab", {0, 0}, false);
    conferir(o.coluna == 3 && o.indice == 2, "para baixo, a seguinte na mesma linha");
}

void trechoDoHistorico() {
    Registro r;
    th::sessao::SessaoTerminal s(std::make_unique<CanalFalso>(r), std::make_unique<EmuladorDeLinhas>(numeradas(40), false), {20, 4});
    const auto linhas = s.trecho(2, 4);
    conferir(linhas == std::vector<std::string>{"linha 2", "linha 3 ERRO disco", "linha 4"}, "texto das linhas pedidas, além da tela");
    conferir(s.trecho(38, 1000).size() == 2, "para no fim do histórico");
    conferir(s.trecho(5, 2).empty(), "intervalo invertido: nada");
}

} // namespace

int main() {
    construcao();
    bombear();
    teclarERedimensionar();
    rolar();
    vistaSeguraComSaidaNova();
    buscaNoHistorico();
    buscaNaMesmaLinha();
    trechoDoHistorico();
    return th::teste::encerrar("sessao_terminal");
}
