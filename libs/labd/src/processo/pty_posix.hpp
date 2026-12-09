#pragma once

#include "nucleo/terminal.hpp"

// Adaptador POSIX da porta AbridorDeTerminais: um pseudoterminal (posix_openpt) por sessão.
// O filho vira líder de sessão com o PTY como terminal de controle, então Ctrl+C, Ctrl+Z e
// SIGWINCH funcionam como num terminal de verdade. Sem shell no host: argv vai direto ao execvp.
namespace th::processo {

class AbridorPty final : public nucleo::AbridorDeTerminais {
public:
    AbridorPty();
    std::unique_ptr<nucleo::CanalTerminal> abrir(const nucleo::PedidoTerminal& pedido) override;
};

} // namespace th::processo
