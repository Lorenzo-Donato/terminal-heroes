#include "protocolo/servidor.hpp"
#include "protocolo/mensagens.hpp"
#include "protocolo/teclas.hpp"

#include <stdexcept>

namespace th::protocolo {
namespace {

constexpr int maximoLeiturasPorBombeada = 16;

std::string gradeDe(std::uint32_t id, sessao::SessaoTerminal& s) {
    return mensagemGrade(id, s.revisao(), s.grade());
}

} // namespace

Servidor::Servidor(AbridorDeSessoes& abridor, std::string versaoLabd)
    : abridor_(abridor), versaoLabd_(std::move(versaoLabd)) {}

std::vector<std::string> Servidor::receber(std::string_view linha) {
    try {
        return tratar(linha);
    } catch (const std::invalid_argument& erro) {
        return {mensagemErro(erro.what())};
    } catch (const std::exception& erro) {
        return {mensagemErro(std::string("falha no labd: ") + erro.what())};
    }
}

Servidor::Estado& Servidor::estado(std::uint32_t id) {
    const auto it = sessoes_.find(id);
    if (it == sessoes_.end()) {
        throw ErroProtocolo("sessão desconhecida");
    }
    return it->second;
}

std::vector<std::string> Servidor::abrir(const std::string& missao, nucleo::TamanhoTerminal tamanho) {
    if (sessoes_.size() >= maximoSessoes) {
        throw ErroProtocolo("sessões demais abertas");
    }
    auto nova = abridor_.abrir(missao, tamanho);
    const std::uint32_t id = proximoId_++;
    Estado& e = sessoes_[id];
    e.sessao = std::move(nova);
    e.missao = missao;
    e.revisaoEnviada = e.sessao->revisao();
    return {mensagemSessaoAberta(id, abridor_.contexto(missao), tamanho), gradeDe(id, *e.sessao)};
}

// Fecha as sessões da missão (avisando o jogo) e volta o laboratório ao estado inicial.
std::vector<std::string> Servidor::reiniciar(const std::string& missao) {
    std::vector<std::string> saida;
    for (auto it = sessoes_.begin(); it != sessoes_.end();) {
        if (it->second.missao == missao) {
            saida.push_back(mensagemSessaoEncerrada(it->first, it->second.sessao->encerrar()));
            it = sessoes_.erase(it);
        } else {
            ++it;
        }
    }
    abridor_.reiniciar(missao);
    saida.push_back(mensagemMissaoReiniciada(missao));
    return saida;
}

std::vector<std::string> Servidor::tratar(std::string_view linha) {
    const Pedido p = interpretarPedido(linha);
    if (p.tipo == TipoPedido::Ola) {
        if (p.versao != versaoProtocolo) {
            throw ErroProtocolo("versão de protocolo não suportada");
        }
        cumprimentado_ = true;
        return {mensagemOla(versaoLabd_)};
    }
    if (!cumprimentado_) {
        throw ErroProtocolo("comece com ola");
    }
    switch (p.tipo) {
    case TipoPedido::AbrirSessao:
        return abrir(p.missao, p.tamanho);
    case TipoPedido::Validar:
        return {mensagemValidacao(p.missao, abridor_.validar(p.missao))};
    case TipoPedido::Reiniciar:
        return reiniciar(p.missao);
    default:
        return tratarSessao(p);
    }
}

std::vector<std::string> Servidor::tratarSessao(const Pedido& p) {
    Estado& e = estado(p.sessao);
    switch (p.tipo) {
    case TipoPedido::Teclar:
        if (p.tecla.empty()) {
            e.sessao->teclar(textoSeguro(p.texto));
        } else if (const auto bytes = bytesDaTecla(p.tecla, p.modificadores)) {
            e.sessao->teclar(*bytes);
        } else {
            throw ErroProtocolo("tecla desconhecida");
        }
        return {};
    case TipoPedido::Colar:
        e.sessao->teclar(textoSeguro(p.texto));
        return {};
    case TipoPedido::Redimensionar:
        e.sessao->redimensionar(p.tamanho);
        return {};
    case TipoPedido::Rolar:
        // A grade nova sai na próxima bombeada, como qualquer mudança de tela.
        if (p.fim) {
            e.sessao->rolarParaFim();
        } else {
            e.sessao->rolar(p.linhas);
        }
        return {};
    case TipoPedido::Ocultar:
        e.visivel = false;
        return {};
    case TipoPedido::Mostrar:
        e.visivel = true;
        e.revisaoEnviada = e.sessao->revisao();
        return {gradeDe(p.sessao, *e.sessao)};
    default: { // Fechar
        const int codigo = e.sessao->encerrar();
        sessoes_.erase(p.sessao);
        return {mensagemSessaoEncerrada(p.sessao, codigo)};
    }
    }
}

std::vector<std::string> Servidor::bombear(std::chrono::milliseconds espera) {
    std::vector<std::string> saida;
    for (auto it = sessoes_.begin(); it != sessoes_.end();) {
        Estado& e = it->second;
        // Só a primeira leitura espera; as seguintes drenam o que já chegou, com um teto para que um
        // programa que não para de escrever (yes) não prenda o laço.
        for (int leituras = 0; leituras < maximoLeiturasPorBombeada && e.sessao->bombear(espera); ++leituras) {
            espera = std::chrono::milliseconds(0);
        }
        if (e.visivel && e.sessao->revisao() != e.revisaoEnviada) {
            e.revisaoEnviada = e.sessao->revisao();
            saida.push_back(gradeDe(it->first, *e.sessao));
        }
        if (!e.sessao->ativa()) {
            saida.push_back(mensagemSessaoEncerrada(it->first, e.sessao->encerrar()));
            it = sessoes_.erase(it);
        } else {
            ++it;
        }
    }
    return saida;
}

} // namespace th::protocolo
