#pragma once

#include <chrono>
#include <cstddef>
#include <string>
#include <vector>

// Porta de execução de processos (arquitetura hexagonal, ADR 0007).
// O domínio (laboratorio) depende só desta interface; o adaptador real fica em processo/.
// Só biblioteca padrão.
namespace th::nucleo {

struct PedidoProcesso {
    std::vector<std::string> argumentos; // argv completo; argumentos[0] é procurado no PATH
    std::string entrada;                 // enviado ao stdin e depois fechado
    std::chrono::milliseconds prazo{std::chrono::seconds(30)};
    std::size_t limiteSaida = 1024 * 1024; // bytes somados de stdout e stderr
};

struct ResultadoProcesso {
    int codigo = -1;     // código de saída; 128 + sinal quando encerrado por sinal
    std::string saida;   // stdout
    std::string erro;    // stderr
    bool estourouPrazo = false;
    bool saidaTruncada = false;

    [[nodiscard]] bool sucesso() const noexcept { return codigo == 0 && !estourouPrazo && !saidaTruncada; }
};

class ExecutorDeProcessos {
public:
    ExecutorDeProcessos() = default;
    ExecutorDeProcessos(const ExecutorDeProcessos&) = delete;
    ExecutorDeProcessos& operator=(const ExecutorDeProcessos&) = delete;
    virtual ~ExecutorDeProcessos() = default;

    // Executa sem shell. Nunca lança por causa do processo filho: falhas viram ResultadoProcesso
    // (programa inexistente = código 127). Lança std::invalid_argument para pedidos malformados.
    virtual ResultadoProcesso executar(const PedidoProcesso& pedido) = 0;
};

} // namespace th::nucleo
