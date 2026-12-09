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
    emulador_->alimentar(bytes);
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

int SessaoTerminal::encerrar() {
    return canal_->encerrar();
}

} // namespace th::sessao
