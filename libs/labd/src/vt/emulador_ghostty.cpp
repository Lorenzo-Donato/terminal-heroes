#include "vt/emulador_ghostty.hpp"

#include <ghostty/vt.h>

#include <array>
#include <stdexcept>
#include <utility>

namespace th::vt {
namespace {

// Tamanho de célula em pixels informado à biblioteca; só importa para relatórios de tamanho.
constexpr std::uint32_t larguraCelulaPx = 8;
constexpr std::uint32_t alturaCelulaPx = 16;

void exigir(GhosttyResult resultado, const char* operacao) {
    if (resultado != GHOSTTY_SUCCESS) {
        throw std::runtime_error(std::string("libghostty-vt: ") + operacao + " falhou");
    }
}

extern "C" void aoResponder(GhosttyTerminal, void* dados, const std::uint8_t* bytes, std::size_t tamanho) {
    static_cast<EmuladorGhostty*>(dados)->anotarResposta(bytes, tamanho);
}

nucleo::Cor corDe(GhosttyRenderStateRowCells celulas, GhosttyRenderStateRowCellsData dado) {
    GhosttyColorRgb rgb{};
    if (ghostty_render_state_row_cells_get(celulas, dado, &rgb) != GHOSTTY_SUCCESS) {
        return {}; // sem cor própria: o frontend usa a cor padrão do tema
    }
    return {rgb.r, rgb.g, rgb.b, false};
}

std::uint8_t estiloDe(const GhosttyStyle& estilo) {
    std::uint8_t bits = 0;
    const auto marcar = [&](GhosttyStyleFlags flag, nucleo::Estilo nosso) {
        if ((estilo.flags & flag) != 0) {
            bits = static_cast<std::uint8_t>(bits | nosso);
        }
    };
    marcar(GHOSTTY_STYLE_FLAG_BOLD, nucleo::negrito);
    marcar(GHOSTTY_STYLE_FLAG_ITALIC, nucleo::italico);
    marcar(GHOSTTY_STYLE_FLAG_FAINT, nucleo::fraco);
    marcar(GHOSTTY_STYLE_FLAG_INVERSE, nucleo::inverso);
    marcar(GHOSTTY_STYLE_FLAG_STRIKETHROUGH, nucleo::riscado);
    marcar(GHOSTTY_STYLE_FLAG_INVISIBLE, nucleo::invisivel);
    if (GHOSTTY_STYLE_UNDERLINE(estilo) != 0) {
        bits = static_cast<std::uint8_t>(bits | nucleo::sublinhado);
    }
    return bits;
}

std::uint8_t larguraDe(GhosttyRenderStateRowCells celulas) {
    GhosttyCell bruta = 0;
    GhosttyCellWide largura = GHOSTTY_CELL_WIDE_NARROW;
    if (ghostty_render_state_row_cells_get(celulas, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_RAW, &bruta) == GHOSTTY_SUCCESS) {
        ghostty_cell_get(bruta, GHOSTTY_CELL_DATA_WIDE, &largura);
    }
    switch (largura) {
    case GHOSTTY_CELL_WIDE_WIDE:
        return 2;
    case GHOSTTY_CELL_WIDE_SPACER_TAIL:
    case GHOSTTY_CELL_WIDE_SPACER_HEAD:
        return 0;
    default:
        return 1;
    }
}

std::string textoDe(GhosttyRenderStateRowCells celulas) {
    std::array<std::uint8_t, 64> bytes{};
    GhosttyBuffer buffer{bytes.data(), bytes.size(), 0};
    if (ghostty_render_state_row_cells_get(celulas, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_UTF8, &buffer) !=
        GHOSTTY_SUCCESS) {
        return {}; // vazio ou grafema maior que 64 bytes (raríssimo): célula em branco
    }
    return {reinterpret_cast<const char*>(bytes.data()), buffer.len};
}

nucleo::Celula celulaDe(GhosttyRenderStateRowCells celulas) {
    nucleo::Celula celula;
    celula.texto = textoDe(celulas);
    celula.largura = larguraDe(celulas);
    GhosttyStyle estilo{};
    if (ghostty_render_state_row_cells_get(celulas, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_STYLE, &estilo) ==
        GHOSTTY_SUCCESS) {
        celula.estilo = estiloDe(estilo);
    }
    celula.frente = corDe(celulas, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_FG_COLOR);
    celula.fundo = corDe(celulas, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_BG_COLOR);
    return celula;
}

nucleo::Rolagem rolagemDe(GhosttyTerminal terminal) {
    GhosttyTerminalScrollbar barra{};
    exigir(ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_SCROLLBAR, &barra), "ler rolagem");
    return {barra.total, barra.offset, barra.len};
}

bool moverVista(GhosttyTerminal terminal, GhosttyTerminalScrollViewport comando) {
    const nucleo::Rolagem antes = rolagemDe(terminal);
    exigir(ghostty_terminal_scroll_viewport(terminal, comando), "rolar");
    return rolagemDe(terminal) != antes;
}

} // namespace

struct EmuladorGhostty::Estado {
    GhosttyTerminal terminal = nullptr;
    GhosttyRenderState tela = nullptr;
    GhosttyRenderStateRowIterator linhas = nullptr;
    GhosttyRenderStateRowCells celulas = nullptr;

    ~Estado() {
        ghostty_render_state_row_cells_free(celulas);
        ghostty_render_state_row_iterator_free(linhas);
        ghostty_render_state_free(tela);
        ghostty_terminal_free(terminal);
    }
};

EmuladorGhostty::EmuladorGhostty(nucleo::TamanhoTerminal tamanho) : estado_(std::make_unique<Estado>()), tamanho_(tamanho) {
    if (!nucleo::tamanhoValido(tamanho)) {
        throw std::invalid_argument("tamanho de terminal inválido");
    }
    exigir(ghostty_terminal_new(nullptr, &estado_->terminal, tamanho.colunas, tamanho.linhas), "criar terminal");
    exigir(ghostty_render_state_new(nullptr, &estado_->tela), "criar estado de tela");
    exigir(ghostty_render_state_row_iterator_new(nullptr, &estado_->linhas), "criar iterador de linhas");
    exigir(ghostty_render_state_row_cells_new(nullptr, &estado_->celulas), "criar iterador de células");
    const std::size_t historico = linhasDeHistorico;
    exigir(ghostty_terminal_set(estado_->terminal, GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_LINES, &historico),
           "limitar histórico");
    // Respostas a consultas (posição do cursor, atributos do dispositivo) voltam ao PTY.
    // Sem callbacks de clipboard, título ou notificação: OSC 52 e afins são ignorados (seguranca.md).
    exigir(ghostty_terminal_set(estado_->terminal, GHOSTTY_TERMINAL_OPT_USERDATA, this), "registrar dados");
    exigir(ghostty_terminal_set(estado_->terminal, GHOSTTY_TERMINAL_OPT_WRITE_PTY,
                                reinterpret_cast<const void*>(&aoResponder)),
           "registrar respostas");
}

EmuladorGhostty::~EmuladorGhostty() = default;

void EmuladorGhostty::alimentar(std::string_view bytes) {
    ghostty_terminal_vt_write(estado_->terminal, reinterpret_cast<const std::uint8_t*>(bytes.data()), bytes.size());
}

void EmuladorGhostty::redimensionar(nucleo::TamanhoTerminal tamanho) {
    if (!nucleo::tamanhoValido(tamanho)) {
        throw std::invalid_argument("tamanho de terminal inválido");
    }
    exigir(ghostty_terminal_resize(estado_->terminal, tamanho.colunas, tamanho.linhas, larguraCelulaPx, alturaCelulaPx),
           "redimensionar");
    tamanho_ = tamanho;
}

nucleo::Grade EmuladorGhostty::grade() {
    exigir(ghostty_render_state_update(estado_->tela, estado_->terminal), "atualizar tela");
    nucleo::Grade grade;
    grade.tamanho = tamanho_;
    exigir(ghostty_render_state_get(estado_->tela, GHOSTTY_RENDER_STATE_DATA_ROW_ITERATOR, &estado_->linhas),
           "ler linhas");
    while (ghostty_render_state_row_iterator_next(estado_->linhas)) {
        exigir(ghostty_render_state_row_get(estado_->linhas, GHOSTTY_RENDER_STATE_ROW_DATA_CELLS, &estado_->celulas),
               "ler células");
        auto& linha = grade.linhas.emplace_back();
        linha.reserve(tamanho_.colunas);
        while (ghostty_render_state_row_cells_next(estado_->celulas)) {
            linha.push_back(celulaDe(estado_->celulas));
        }
    }
    GhosttyRenderStateCursor cursor = GHOSTTY_INIT_SIZED(GhosttyRenderStateCursor);
    exigir(ghostty_render_state_get(estado_->tela, GHOSTTY_RENDER_STATE_DATA_CURSOR, &cursor), "ler cursor");
    // Com a vista no histórico, o cursor fica fora da tela e viewport_has_value é falso.
    grade.cursor = {cursor.viewport_x, cursor.viewport_y, cursor.visible && cursor.viewport_has_value};
    grade.rolagem = rolagemDe(estado_->terminal);
    exigir(ghostty_render_state_clean(estado_->tela), "limpar estado de tela");
    return grade;
}

nucleo::Rolagem EmuladorGhostty::rolagem() {
    return rolagemDe(estado_->terminal);
}

bool EmuladorGhostty::rolar(std::int32_t linhas) {
    if (linhas == 0) {
        return false;
    }
    GhosttyTerminalScrollViewport comando{};
    comando.tag = GHOSTTY_TERMINAL_SCROLL_VIEWPORT_DELTA;
    comando.value.delta = linhas;
    return moverVista(estado_->terminal, comando);
}

bool EmuladorGhostty::rolarParaFim() {
    GhosttyTerminalScrollViewport comando{};
    comando.tag = GHOSTTY_TERMINAL_SCROLL_VIEWPORT_BOTTOM;
    return moverVista(estado_->terminal, comando);
}

std::string EmuladorGhostty::respostas() {
    return std::exchange(respostas_, {});
}

void EmuladorGhostty::anotarResposta(const std::uint8_t* dados, std::size_t tamanho) {
    respostas_.append(reinterpret_cast<const char*>(dados), tamanho);
}

} // namespace th::vt
