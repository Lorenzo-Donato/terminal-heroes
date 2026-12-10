#include "protocolo/teclas.hpp"

#include <array>
#include <utility>

namespace th::protocolo {
namespace {

struct Tecla {
    std::string_view nome;
    std::string_view bytes;   // sem modificadores
    char finalCsi = 0;        // para setas, Home e End com modificadores: ESC [ 1 ; m <final>
    int numeroTil = 0;        // para Insert, Delete, PageUp/Down e F5+: ESC [ n ; m ~
};

constexpr std::array teclas{
    Tecla{"Enter", "\r"},          Tecla{"Backspace", "\x7f"},     Tecla{"Tab", "\t"},
    Tecla{"Escape", "\x1b"},       Tecla{"Up", "\x1b[A", 'A'},     Tecla{"Down", "\x1b[B", 'B'},
    Tecla{"Right", "\x1b[C", 'C'}, Tecla{"Left", "\x1b[D", 'D'},   Tecla{"Home", "\x1b[H", 'H'},
    Tecla{"End", "\x1b[F", 'F'},   Tecla{"Insert", "\x1b[2~", 0, 2}, Tecla{"Delete", "\x1b[3~", 0, 3},
    Tecla{"PageUp", "\x1b[5~", 0, 5}, Tecla{"PageDown", "\x1b[6~", 0, 6},
    Tecla{"F1", "\x1bOP", 'P'},    Tecla{"F2", "\x1bOQ", 'Q'},     Tecla{"F3", "\x1bOR", 'R'},
    Tecla{"F4", "\x1bOS", 'S'},    Tecla{"F5", "\x1b[15~", 0, 15}, Tecla{"F6", "\x1b[17~", 0, 17},
    Tecla{"F7", "\x1b[18~", 0, 18}, Tecla{"F8", "\x1b[19~", 0, 19}, Tecla{"F9", "\x1b[20~", 0, 20},
    Tecla{"F10", "\x1b[21~", 0, 21}, Tecla{"F11", "\x1b[23~", 0, 23}, Tecla{"F12", "\x1b[24~", 0, 24},
};

// Parâmetro de modificador do xterm: 1 + shift + 2*alt + 4*ctrl.
int parametro(Modificadores m) {
    return 1 + (m.shift ? 1 : 0) + (m.alt ? 2 : 0) + (m.ctrl ? 4 : 0);
}

std::string comModificadores(const Tecla& t, Modificadores m) {
    const std::string p = std::to_string(parametro(m));
    if (t.finalCsi != 0) {
        return "\x1b[1;" + p + t.finalCsi;
    }
    return "\x1b[" + std::to_string(t.numeroTil) + ";" + p + "~";
}

std::optional<std::string> letra(char c, Modificadores m) {
    std::string bytes(1, m.ctrl ? static_cast<char>(c & 0x1f) : (m.shift ? static_cast<char>(c - 'a' + 'A') : c));
    return m.alt ? "\x1b" + bytes : bytes;
}

// Ctrl com símbolo, como no xterm: Ctrl+Espaço e Ctrl+@ (NUL, marca do Readline), Ctrl+[ (ESC),
// Ctrl+\\ (SIGQUIT), Ctrl+] (telnet), Ctrl+^ e Ctrl+_ ou Ctrl+/ (desfazer do Readline).
std::optional<std::string> simboloComCtrl(std::string_view nome, Modificadores m) {
    if (!m.ctrl) {
        return std::nullopt;
    }
    char byte = 0;
    if (nome == "Space") {
        byte = 0;
    } else if (nome == "/") {
        byte = 0x1f;
    } else if (nome.size() == 1 && std::string_view("@[\\]^_").find(nome[0]) != std::string_view::npos) {
        byte = static_cast<char>(nome[0] & 0x1f);
    } else {
        return std::nullopt;
    }
    const std::string bytes(1, byte);
    return m.alt ? "\x1b" + bytes : bytes;
}

} // namespace

std::optional<std::string> bytesDaTecla(std::string_view nome, Modificadores m) {
    if (nome.size() == 1 && nome[0] >= 'a' && nome[0] <= 'z') {
        return letra(nome[0], m);
    }
    if (auto simbolo = simboloComCtrl(nome, m)) {
        return simbolo;
    }
    for (const Tecla& t : teclas) {
        if (t.nome != nome) {
            continue;
        }
        if (nome == "Tab" && m.shift) {
            return std::string("\x1b[Z");
        }
        const bool temModificador = m.ctrl || m.alt || m.shift;
        if (temModificador && (t.finalCsi != 0 || t.numeroTil != 0)) {
            return comModificadores(t, m);
        }
        std::string bytes(t.bytes);
        return m.alt ? "\x1b" + bytes : bytes;
    }
    return std::nullopt;
}

std::string textoSeguro(std::string_view texto) {
    std::string seguro;
    seguro.reserve(texto.size());
    for (std::size_t i = 0; i < texto.size(); ++i) {
        const auto c = static_cast<unsigned char>(texto[i]);
        if (c == '\r' && i + 1 < texto.size() && texto[i + 1] == '\n') {
            continue; // \r\n vira um Enter só
        }
        if (c == '\n' || c == '\r') {
            seguro += '\r';
        } else if (c == '\t' || (c >= 0x20 && c != 0x7f)) {
            seguro += static_cast<char>(c); // inclui UTF-8 (bytes >= 0x80)
        }
    }
    return seguro;
}

} // namespace th::protocolo
