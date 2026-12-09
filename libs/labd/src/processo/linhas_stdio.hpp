#pragma once

#include <chrono>
#include <optional>
#include <string>
#include <string_view>
#include <vector>

// Linhas de texto por stdin/stdout: o transporte do protocolo local quando a Godot inicia o labd
// como processo filho (OS.execute_with_pipe). Só os dois processos enxergam o canal.
namespace th::processo {

class LeitorDeLinhas {
public:
    // Linhas maiores que `maximo` são descartadas inteiras (e sinalizadas como linha vazia).
    explicit LeitorDeLinhas(int descritor, std::size_t maximo);

    // Espera até `espera` e devolve as linhas completas que chegaram (sem '\n'), ou nullopt quando
    // a entrada terminou.
    std::optional<std::vector<std::string>> ler(std::chrono::milliseconds espera);

private:
    int descritor_;
    std::size_t maximo_;
    std::string pendente_;
    bool descartando_ = false;
};

// Escreve uma linha ('\n' no fim) inteira no descritor.
void escreverLinha(int descritor, std::string_view linha);

} // namespace th::processo
