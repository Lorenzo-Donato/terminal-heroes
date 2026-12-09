#pragma once

#include "nucleo/terminal.hpp"

#include <optional>

// Liga o terminal de quem rodou o labd a um CanalTerminal: é o "jogar sem a Godot" do M2,
// útil para testar missões e para depurar. A Godot usa o protocolo local, não isto.
namespace th::processo {

// Tamanho do terminal ligado ao stdout, se houver um.
[[nodiscard]] std::optional<nucleo::TamanhoTerminal> tamanhoTerminalLocal();

// Põe o terminal local em modo bruto (se stdin for um terminal), repassa stdin ao canal e a saída
// do canal ao stdout, acompanha o redimensionamento da janela e devolve o código de saída do canal.
// Se stdin acabar (entrada redirecionada), envia Ctrl+D uma vez e espera o canal terminar.
int conectarTerminalLocal(nucleo::CanalTerminal& canal);

} // namespace th::processo
