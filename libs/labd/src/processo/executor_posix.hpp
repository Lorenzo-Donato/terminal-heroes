#pragma once

#include "nucleo/processo.hpp"

// Adaptador POSIX da porta ExecutorDeProcessos: fork + execvp, sem shell (ADR 0005).
// O filho roda num grupo de processos próprio; prazo ou excesso de saída encerram o grupo inteiro.
namespace th::processo {

class ExecutorPosix final : public nucleo::ExecutorDeProcessos {
public:
    // Ignora SIGPIPE no processo (uma vez): escrever no stdin de um filho que já saiu
    // deve virar erro de escrita, não derrubar o labd.
    ExecutorPosix();
    nucleo::ResultadoProcesso executar(const nucleo::PedidoProcesso& pedido) override;
};

} // namespace th::processo
