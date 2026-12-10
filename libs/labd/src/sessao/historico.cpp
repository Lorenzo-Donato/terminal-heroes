#include "sessao/historico.hpp"

#include <algorithm>
#include <cctype>

namespace th::sessao {
namespace {

char minuscula(char c) { return static_cast<char>(std::tolower(static_cast<unsigned char>(c))); }

std::string emMinusculas(std::string_view texto) {
    std::string saida(texto);
    std::transform(saida.begin(), saida.end(), saida.begin(), minuscula);
    return saida;
}

struct Achado {
    std::int64_t linha;
    std::size_t byte;
    std::int32_t coluna;
};

// Chave de ordem de leitura: linha e coluna juntas.
std::int64_t chave(std::int64_t linha, std::int32_t coluna) { return linha * 65536 + coluna; }

std::vector<Achado> todas(const std::vector<LinhaDeTexto>& linhas, const std::string& termo) {
    std::vector<Achado> achados;
    for (std::size_t i = 0; i < linhas.size(); ++i) {
        const std::string texto = emMinusculas(linhas[i].texto);
        for (std::size_t pos = texto.find(termo); pos != std::string::npos; pos = texto.find(termo, pos + 1)) {
            achados.push_back({static_cast<std::int64_t>(i), pos, linhas[i].coluna[pos]});
        }
    }
    return achados;
}

} // namespace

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

Ocorrencia procurar(const std::vector<LinhaDeTexto>& linhas, std::string_view termo, PontoDeBusca de,
                    bool paraCima) {
    if (termo.empty()) {
        return {};
    }
    const std::vector<Achado> achados = todas(linhas, emMinusculas(termo));
    if (achados.empty()) {
        return {};
    }
    // Sem coluna, o ponto é a linha inteira: para cima vale o começo dela, para baixo o fim.
    const std::int32_t coluna = de.coluna >= 0 ? de.coluna : (paraCima ? 0 : 65535);
    const std::int64_t ponto = chave(de.linha, coluna);
    const Achado* escolhido = nullptr;
    if (paraCima) {
        const auto it = std::find_if(achados.rbegin(), achados.rend(), [&](const Achado& a) { return chave(a.linha, a.coluna) < ponto; });
        escolhido = it != achados.rend() ? &*it : &achados.back();
    } else {
        const auto it = std::find_if(achados.begin(), achados.end(), [&](const Achado& a) { return chave(a.linha, a.coluna) > ponto; });
        escolhido = it != achados.end() ? &*it : &achados.front();
    }
    const LinhaDeTexto& linha = linhas[static_cast<std::size_t>(escolhido->linha)];
    const std::uint16_t inicio = linha.coluna[escolhido->byte];
    const std::uint16_t ultimo = linha.coluna[escolhido->byte + termo.size() - 1];
    const auto indice = static_cast<std::size_t>(escolhido - achados.data()) + 1;
    return {escolhido->linha, inicio, static_cast<std::uint16_t>(ultimo - inicio + 1), indice, achados.size()};
}

} // namespace th::sessao
