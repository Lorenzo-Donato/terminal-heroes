#include "sessao/sessao_terminal.hpp"

#include <stdexcept>
#include <string>

namespace th::sessao {

SessaoTerminal::SessaoTerminal(std::unique_ptr<nucleo::CanalTerminal> canal,
                               std::unique_ptr<nucleo::EmuladorTerminal> emulador, nucleo::TamanhoTerminal tamanho)
    : canal_(std::move(canal)), emulador_(std::move(emulador)), tamanho_(tamanho) {
    if (!canal_ || !emulador_) {
        throw std::invalid_argument("sessão precisa de canal e emulador");
    }
    redimensionar(tamanho);
}

bool SessaoTerminal::bombear(std::chrono::milliseconds espera) {
    const std::string bytes = canal_->ler(espera);
    if (bytes.empty()) {
        return false;
    }
    const nucleo::Rolagem antes = emulador_->rolagem();
    emulador_->alimentar(bytes);
    if (const nucleo::Rolagem depois = emulador_->rolagem(); !antes.noFim() && depois.noFim()) {
        // O emulador foi para o fim com a saída nova: devolve a vista à linha que o jogador lia.
        (void)emulador_->rolar(static_cast<std::int32_t>(antes.deslocamento) - static_cast<std::int32_t>(depois.deslocamento));
    }
    if (const std::string resposta = emulador_->respostas(); !resposta.empty()) {
        canal_->escrever(resposta);
    }
    ++revisao_;
    return true;
}

void SessaoTerminal::teclar(std::string_view bytes) {
    rolarParaFim();
    canal_->escrever(bytes);
}

bool SessaoTerminal::rolar(std::int32_t linhas) {
    if (!emulador_->rolar(linhas)) {
        return false;
    }
    ++revisao_;
    return true;
}

bool SessaoTerminal::rolarParaFim() {
    if (!emulador_->rolarParaFim()) {
        return false;
    }
    ++revisao_;
    return true;
}

void SessaoTerminal::redimensionar(nucleo::TamanhoTerminal tamanho) {
    if (!nucleo::tamanhoValido(tamanho)) {
        throw std::invalid_argument("tamanho de terminal inválido");
    }
    emulador_->redimensionar(tamanho);
    canal_->redimensionar(tamanho);
    tamanho_ = tamanho;
    ++revisao_;
}

const std::vector<LinhaDeTexto>& SessaoTerminal::historico() {
    if (temHistorico_ && revisaoDoHistorico_ == revisao_) {
        return historico_;
    }
    const nucleo::Rolagem antes = emulador_->rolagem();
    std::vector<LinhaDeTexto> linhas(antes.total);
    (void)emulador_->rolar(-static_cast<std::int32_t>(antes.total));
    for (;;) {
        const nucleo::Grade g = emulador_->grade();
        for (std::size_t i = 0; i < g.linhas.size(); ++i) {
            if (const std::uint64_t absoluta = g.rolagem.deslocamento + i; absoluta < linhas.size()) {
                linhas[absoluta] = linhaDeTexto(g.linhas[i]);
            }
        }
        if (g.rolagem.noFim() || g.rolagem.visivel == 0 || !emulador_->rolar(static_cast<std::int32_t>(g.rolagem.visivel))) {
            break;
        }
    }
    const nucleo::Rolagem agora = emulador_->rolagem();
    (void)emulador_->rolar(static_cast<std::int32_t>(antes.deslocamento) - static_cast<std::int32_t>(agora.deslocamento));
    historico_ = std::move(linhas);
    revisaoDoHistorico_ = revisao_;
    temHistorico_ = true;
    return historico_;
}

void SessaoTerminal::mostrarLinha(std::uint64_t linha) {
    const nucleo::Rolagem r = emulador_->rolagem();
    if (linha >= r.deslocamento && linha < r.deslocamento + r.visivel) {
        return;
    }
    const auto alvo = static_cast<std::int64_t>(linha) - static_cast<std::int64_t>(r.visivel / 2);
    if (emulador_->rolar(static_cast<std::int32_t>(alvo - static_cast<std::int64_t>(r.deslocamento)))) {
        ++revisao_;
        revisaoDoHistorico_ = revisao_; // só a vista mudou: o texto guardado continua valendo
    }
}

Ocorrencia SessaoTerminal::buscar(std::string_view termo, std::int64_t aPartirDe, bool paraCima) {
    if (aPartirDe < 0) {
        const nucleo::Rolagem r = emulador_->rolagem();
        aPartirDe = paraCima ? static_cast<std::int64_t>(r.deslocamento + r.visivel) : static_cast<std::int64_t>(r.deslocamento) - 1;
    }
    const Ocorrencia achada = procurar(historico(), termo, aPartirDe, paraCima);
    if (achada.linha >= 0) {
        mostrarLinha(static_cast<std::uint64_t>(achada.linha));
    }
    return achada;
}

std::vector<std::string> SessaoTerminal::trecho(std::uint64_t de, std::uint64_t ate) {
    const std::vector<LinhaDeTexto>& linhas = historico();
    std::vector<std::string> saida;
    std::size_t bytes = 0;
    for (std::uint64_t i = de; i <= ate && i < linhas.size() && saida.size() < maximoLinhasTrecho; ++i) {
        bytes += linhas[i].texto.size() + 1;
        if (bytes > maximoBytesTrecho) {
            break;
        }
        saida.push_back(linhas[i].texto);
    }
    return saida;
}

int SessaoTerminal::encerrar() {
    return canal_->encerrar();
}

} // namespace th::sessao
