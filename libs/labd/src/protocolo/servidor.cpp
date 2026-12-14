#include "protocolo/servidor.hpp"
#include "protocolo/mensagens.hpp"
#include "protocolo/teclas.hpp"

#include <algorithm>
#include <stdexcept>
#include <utility>

namespace th::protocolo {
namespace {

constexpr int maximoLeiturasPorBombeada = 16;

std::string gradeDe(std::uint32_t id, sessao::SessaoTerminal& s, std::optional<nucleo::Grade>& anterior, bool completa) {
    nucleo::Grade atual = s.grade();
    std::string resposta = completa ? mensagemGrade(id, s.revisao(), atual)
                                    : mensagemGradeIncremental(id, s.revisao(), atual, anterior);
    anterior = std::move(atual);
    return resposta;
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

std::vector<std::string> Servidor::abrir(const Pedido& p) {
    try {
        if (sessoes_.size() >= maximoSessoes) {
            throw ErroProtocolo("sessões demais abertas");
        }
        if (!p.terminal.empty() && std::any_of(sessoes_.begin(), sessoes_.end(),
                [&p](const auto& aberta) { return aberta.second.terminal == p.terminal; })) {
            throw ErroProtocolo("terminal já tem uma sessão");
        }
        const auto contexto = abridor_.contexto(p.missao, p.terminal);
        auto nova = abridor_.abrir(p.missao, p.tamanho, p.terminal);
        const std::uint32_t id = proximoId_++;
        Estado& e = sessoes_[id];
        e.sessao = std::move(nova);
        e.missao = p.missao;
        e.terminal = p.terminal;
        e.revisaoEnviada = e.sessao->revisao();
        return {mensagemSessaoAberta(id, contexto, p.tamanho, p.missao), gradeDe(id, *e.sessao, e.ultimaGrade, true)};
    } catch (const std::invalid_argument& erro) {
        return {mensagemErro(erro.what(), 0, p.terminal)};
    } catch (const std::exception& erro) {
        return {mensagemErro(std::string("falha no labd: ") + erro.what(), 0, p.terminal)};
    }
}

void Servidor::validar(const std::string& missao, std::uint32_t sessao) {
    const auto it = validacoes_.find(missao);
    if (it != validacoes_.end()) {
        it->second.repetir = sessao;
        return;
    }
    AbridorDeSessoes* abridor = &abridor_;
    auto resultado = std::async(std::launch::async, [abridor, missao] { return abridor->validar(missao); });
    validacoes_.emplace(missao, Validacao{std::move(resultado), sessao, std::nullopt});
}

void Servidor::colherValidacoes(std::vector<std::string>& saida) {
    using namespace std::chrono_literals;
    for (auto it = validacoes_.begin(); it != validacoes_.end();) {
        if (it->second.resultado.wait_for(0ms) != std::future_status::ready) {
            ++it;
            continue;
        }
        const std::string missao = it->first;
        const auto sessao = it->second.sessao;
        const auto repetir = it->second.repetir;
        if (sessao == 0 || sessoes_.contains(sessao)) {
            try {
                const auto resultado = it->second.resultado.get();
                saida.push_back(mensagemValidacao(missao, resultado, sessao, ++revisaoValidacao_));
            } catch (const std::exception& erro) {
                saida.push_back(mensagemErro(erro.what(), sessao));
            }
        }
        it = validacoes_.erase(it);
        if (repetir && (*repetir == 0 || sessoes_.contains(*repetir))) {
            validar(missao, *repetir);
        }
    }
}

// Fecha as sessões da missão (avisando o jogo) e volta o laboratório ao estado inicial. Uma
// validação em andamento termina antes e é descartada: o resultado seria do estado antigo.
std::vector<std::string> Servidor::reiniciar(const std::string& missao) {
    if (const auto v = validacoes_.find(missao); v != validacoes_.end()) {
        v->second.resultado.wait();
        validacoes_.erase(v);
    }
    std::vector<std::string> saida;
    for (auto it = sessoes_.begin(); it != sessoes_.end();) {
        if (it->second.missao == missao) {
            saida.push_back(mensagemSessaoEncerrada(it->first, it->second.sessao->encerrar()));
            it = sessoes_.erase(it);
        } else {
            ++it;
        }
    }
    try {
        abridor_.reiniciar(missao);
        saida.push_back(mensagemMissaoReiniciada(missao));
    } catch (const std::exception& erro) {
        saida.push_back(mensagemErro(erro.what()));
    }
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
        return abrir(p);
    case TipoPedido::Validar:
        if (p.sessao != 0 && estado(p.sessao).missao != p.missao) {
            throw ErroProtocolo("a sessão não pertence à missão solicitada");
        }
        validar(p.missao, p.sessao);
        return {};
    case TipoPedido::Reiniciar:
        return reiniciar(p.missao);
    case TipoPedido::Encerrar:
        encerrando_ = true;
        return {};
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
        abridor_.trabalhoAlterado(e.missao);
        return {};
    case TipoPedido::Colar:
        // Defesa em camadas: sem controles aqui e, no emulador, a codificação da própria biblioteca.
        e.sessao->colar(textoSeguro(p.texto));
        abridor_.trabalhoAlterado(e.missao);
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
        return {gradeDe(p.sessao, *e.sessao, e.ultimaGrade, true)};
    case TipoPedido::Buscar: {
        // A vista vai até a ocorrência; a grade nova sai na próxima bombeada.
        const nucleo::ResultadoBusca o = e.sessao->buscar(p.texto, p.paraCima);
        return {mensagemBusca(p.sessao, p.texto, o)};
    }
    case TipoPedido::Trecho:
        return {mensagemTrecho(p.sessao, p.de, e.sessao->trecho(p.de, p.ate))};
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
            saida.push_back(gradeDe(it->first, *e.sessao, e.ultimaGrade, false));
        }
        if (!e.sessao->ativa()) {
            saida.push_back(mensagemSessaoEncerrada(it->first, e.sessao->encerrar()));
            it = sessoes_.erase(it);
        } else {
            ++it;
        }
    }
    colherValidacoes(saida);
    return saida;
}

} // namespace th::protocolo
