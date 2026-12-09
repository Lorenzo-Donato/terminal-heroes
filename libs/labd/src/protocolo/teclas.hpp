#pragma once

#include <optional>
#include <string>
#include <string_view>

// Codificação de teclas especiais em bytes de terminal (xterm). O frontend manda texto comum como
// texto e nomeia as teclas especiais; o labd decide os bytes (ADR 0003), nunca o frontend.
namespace th::protocolo {

struct Modificadores {
    bool ctrl = false;
    bool alt = false;
    bool shift = false;
};

// Nomes aceitos: Enter, Backspace, Tab, Escape, Up, Down, Left, Right, Home, End, Insert, Delete,
// PageUp, PageDown, F1 a F12, e uma letra de "a" a "z" (útil com ctrl, como Ctrl+C).
// Devolve nullopt para nomes desconhecidos.
[[nodiscard]] std::optional<std::string> bytesDaTecla(std::string_view nome, Modificadores modificadores);

// Texto colado ou digitado vira bytes seguros: quebras de linha viram Enter (\r) e caracteres de
// controle (ESC incluso) são descartados, para que colar não injete sequências no terminal.
[[nodiscard]] std::string textoSeguro(std::string_view texto);

} // namespace th::protocolo
