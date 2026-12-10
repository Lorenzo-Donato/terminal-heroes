#include "sessao/historico.hpp"

namespace th::sessao {

LinhaDeTexto linhaDeTexto(const std::vector<nucleo::Celula>& celulas) {
    LinhaDeTexto linha;
    for (std::size_t c = 0; c < celulas.size(); ++c) {
        const nucleo::Celula& celula = celulas[c];
        if (celula.largura == 0) {
            continue; // segunda coluna de um caractere largo
        }
        const std::string& texto = celula.texto.empty() ? std::string(" ") : celula.texto;
        linha.texto += texto;
        linha.coluna.insert(linha.coluna.end(), texto.size(), static_cast<std::uint16_t>(c));
    }
    const std::size_t fim = linha.texto.find_last_not_of(' ') + 1; // npos + 1 == 0: linha em branco
    linha.texto.resize(fim);
    linha.coluna.resize(fim);
    return linha;
}

} // namespace th::sessao
