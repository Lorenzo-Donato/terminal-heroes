// Testes do adaptador da libghostty-vt: a grade precisa refletir texto, estilos, cores,
// caracteres largos, cursor e respostas do terminal. Só compila com TH_GHOSTTY=ON.
#include "vt/emulador_ghostty.hpp"
#include "verificacao.hpp"

#include <string>

namespace {

using th::nucleo::Estilo;
using th::teste::conferir;
using th::vt::EmuladorGhostty;

void texto() {
    EmuladorGhostty e({40, 5});
    e.alimentar("penguin@antarctica:~$ ls\r\nestacao  radio.txt\r\n");
    const auto g = e.grade();
    conferir(g.linhas.size() == 5 && g.linhas.at(0).size() == 40, "grade 40x5");
    conferir(g.textoDaLinha(0) == "penguin@antarctica:~$ ls", "primeira linha");
    conferir(g.textoDaLinha(1) == "estacao  radio.txt", "segunda linha");
    conferir(g.cursor.linha == 2 && g.cursor.coluna == 0, "cursor no começo da terceira linha");
}

void estilosECores() {
    EmuladorGhostty e({40, 5});
    e.alimentar("\x1b[1;32mOK\x1b[0m \x1b[4;38;2;255;128;0mlaranja\x1b[0m");
    const auto g = e.grade();
    const auto& o = g.linhas.at(0).at(0);
    conferir(o.texto == "O" && (o.estilo & Estilo::negrito) != 0, "negrito");
    conferir(!o.frente.padrao && o.frente.g > o.frente.r, "verde da paleta resolvido em RGB");
    const auto& espaco = g.linhas.at(0).at(2);
    conferir(espaco.frente.padrao && espaco.estilo == 0, "reset volta ao padrão");
    const auto& l = g.linhas.at(0).at(3);
    conferir((l.estilo & Estilo::sublinhado) != 0, "sublinhado");
    conferir(l.frente == th::nucleo::Cor{255, 128, 0, false}, "cor 24 bits");
}

void largosEUtf8() {
    EmuladorGhostty e({20, 3});
    e.alimentar("pinguim 🐧 é");
    const auto g = e.grade();
    conferir(g.textoDaLinha(0) == "pinguim 🐧 é", "UTF-8 e emoji preservados");
    const auto& emoji = g.linhas.at(0).at(8);
    conferir(emoji.texto == "🐧" && emoji.largura == 2, "emoji ocupa duas colunas");
    conferir(g.linhas.at(0).at(9).largura == 0, "coluna seguinte é continuação");
}

void limparERedimensionar() {
    EmuladorGhostty e({20, 3});
    e.alimentar("lixo\r\nmais lixo\x1b[2J\x1b[H");
    auto g = e.grade();
    conferir(g.texto() == "\n\n\n", "clear apaga a tela");
    conferir(g.cursor.linha == 0 && g.cursor.coluna == 0, "cursor no topo");
    e.redimensionar({30, 6});
    g = e.grade();
    conferir(g.linhas.size() == 6 && g.linhas.at(0).size() == 30 && g.tamanho.colunas == 30, "redimensionado");
    conferir(th::teste::lanca([&] { e.redimensionar({0, 0}); }), "tamanho inválido recusado");
}

void respostas() {
    EmuladorGhostty e({20, 3});
    e.alimentar("abc\x1b[6n");
    const std::string r = e.respostas();
    conferir(r == "\x1b[1;4R", "responde à consulta de posição do cursor");
    conferir(e.respostas().empty(), "fila de respostas esvazia");
}

void segurancaOsc() {
    EmuladorGhostty e({20, 3});
    e.alimentar("\x1b]52;c;cGVuZ3Vpbg==\x07\x1b]0;titulo\x07ok");
    conferir(e.grade().textoDaLinha(0) == "ok", "OSC de clipboard e título não aparecem na tela");
    conferir(e.respostas().empty(), "OSC 52 não gera resposta");
    e.alimentar("\x1b]52;c;?\x07");
    conferir(e.respostas().empty(), "consulta OSC 52 não lê a área de transferência do jogador");
}

// A busca é da libghostty-vt: o adaptador só traduz a ocorrência selecionada para linha e coluna.
void busca() {
    EmuladorGhostty e({20, 4});
    for (int i = 0; i < 30; ++i) {
        e.alimentar("linha " + std::to_string(i) + (i % 7 == 3 ? " ERRO ok" : "") + "\r\n");
    }
    auto achada = e.buscar("erro", true);
    conferir(achada.linha == 24 && achada.coluna == 9 && achada.comprimento == 4, "a mais nova, sem diferenciar maiúsculas");
    conferir(achada.total == 4 && achada.indice == 4, "índice em ordem de leitura: " + std::to_string(achada.indice));
    achada = e.buscar("erro", true);
    conferir(achada.linha == 17 && achada.indice == 3, "para cima, a anterior");
    const auto r = e.rolagem();
    conferir(r.deslocamento <= 17 && 17 < r.deslocamento + r.visivel, "a vista vai até a ocorrência");
    conferir(e.buscar("erro", false).linha == 24, "para baixo, de volta à mais nova");
    conferir(e.buscar("pinguim", true).linha == -1 && e.buscar("", true).linha == -1, "sem ocorrência ou sem termo");
}

void colagem() {
    EmuladorGhostty e({20, 4});
    conferir(e.codificarColagem("ls\n") == "ls\r", "sem bracketed paste, nova linha vira Enter");
    conferir(e.codificarColagem("a\x1b[201~b").find('\x1b') == std::string::npos, "ESC some da colagem");
    e.alimentar("\x1b[?2004h");
    const std::string entre = e.codificarColagem("echo oi\n");
    conferir(entre.rfind("\x1b[200~", 0) == 0 && entre.find("\x1b[201~") == entre.size() - 6,
             "com o modo 2004 ligado, a colagem vai entre os marcadores");
}

} // namespace

void historico() {
    EmuladorGhostty e({20, 4});
    for (int i = 1; i <= 30; ++i) {
        e.alimentar("linha " + std::to_string(i) + "\r\n");
    }
    auto g = e.grade();
    conferir(g.rolagem.noFim() && g.rolagem.visivel == 4 && g.rolagem.total >= 30, "vista no fim, com histórico");
    conferir(g.cursor.visivel, "cursor visível no fim");
    conferir(!e.rolar(5), "no fim, descer não muda nada");
    conferir(e.rolar(-10), "subir no histórico");
    g = e.grade();
    conferir(!g.rolagem.noFim() && g.rolagem.deslocamento + g.rolagem.visivel + 10 == g.rolagem.total,
             "deslocamento recua 10 linhas");
    // No fim, a tela mostrava "linha 28" a "linha 30" e a linha vazia do cursor; 10 acima, "linha 18".
    const std::string topo = "a tela mostra o histórico (achou: " + g.textoDaLinha(0) + ")";
    conferir(g.textoDaLinha(0) == "linha 18", topo.c_str());
    conferir(!g.cursor.visivel, "cursor fora da vista some");
    e.alimentar("linha 31\r\n");
    conferir(e.grade().textoDaLinha(0) == "linha 18", "saída nova não puxa a vista rolada");
    conferir(e.rolar(-1000) && e.grade().rolagem.deslocamento == 0, "para no topo");
    conferir(e.grade().textoDaLinha(0) == "linha 1", "topo é a primeira linha");
    conferir(e.rolarParaFim() && e.grade().rolagem.noFim(), "volta ao fim");
    conferir(!e.rolarParaFim(), "já no fim");
    conferir(!e.grade().alternativa, "o shell usa a grade principal");
    e.alimentar("\x1b[?1049hmanual");
    conferir(e.grade().alternativa, "o paginador usa a grade alternativa");
    e.alimentar("\x1b[?1049l");
    conferir(!e.grade().alternativa && e.grade().rolagem.total >= 30, "sair do paginador restaura o histórico");
}

int main() {
    historico();
    texto();
    estilosECores();
    largosEUtf8();
    limparERedimensionar();
    respostas();
    segurancaOsc();
    busca();
    colagem();
    return th::teste::encerrar("emulador_ghostty");
}
