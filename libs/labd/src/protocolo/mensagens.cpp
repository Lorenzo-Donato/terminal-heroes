#include "protocolo/mensagens.hpp"
#include "nucleo/identificadores.hpp"

#include <nlohmann/json.hpp>

#include <array>
#include <cstdio>
#include <limits>
#include <utility>

namespace th::protocolo {
namespace {

using json = nlohmann::json;

constexpr std::array<std::pair<std::string_view, TipoPedido>, 14> tipos{{
    {"ola", TipoPedido::Ola},
    {"abrir_sessao", TipoPedido::AbrirSessao},
    {"teclar", TipoPedido::Teclar},
    {"colar", TipoPedido::Colar},
    {"redimensionar", TipoPedido::Redimensionar},
    {"rolar", TipoPedido::Rolar},
    {"ocultar", TipoPedido::Ocultar},
    {"mostrar", TipoPedido::Mostrar},
    {"fechar", TipoPedido::Fechar},
    {"validar", TipoPedido::Validar},
    {"reiniciar", TipoPedido::Reiniciar},
    {"buscar", TipoPedido::Buscar},
    {"trecho", TipoPedido::Trecho},
    {"encerrar", TipoPedido::Encerrar},
}};

TipoPedido tipoDe(const json& j) {
    const std::string tipo = j.value("tipo", "");
    for (const auto& [nome, valor] : tipos) {
        if (nome == tipo) {
            return valor;
        }
    }
    throw ErroProtocolo("tipo de pedido desconhecido");
}

std::string texto(const json& j, const char* campo, std::size_t maximo, bool obrigatorio) {
    if (!j.contains(campo)) {
        if (obrigatorio) {
            throw ErroProtocolo(std::string("campo obrigatório: ") + campo);
        }
        return {};
    }
    if (!j.at(campo).is_string()) {
        throw ErroProtocolo(std::string("campo deve ser texto: ") + campo);
    }
    std::string valor = j.at(campo).get<std::string>();
    if (valor.size() > maximo) {
        throw ErroProtocolo(std::string("campo grande demais: ") + campo);
    }
    return valor;
}

std::uint32_t inteiro(const json& j, const char* campo, std::uint32_t maximo) {
    if (!j.contains(campo) || !j.at(campo).is_number_unsigned()) {
        throw ErroProtocolo(std::string("campo numérico obrigatório: ") + campo);
    }
    const auto valor = j.at(campo).get<std::uint64_t>();
    if (valor > maximo) {
        throw ErroProtocolo(std::string("campo fora do limite: ") + campo);
    }
    return static_cast<std::uint32_t>(valor);
}

std::int32_t inteiroComSinal(const json& j, const char* campo, std::int32_t maximo) {
    if (!j.at(campo).is_number_integer()) {
        throw ErroProtocolo(std::string("campo deve ser inteiro: ") + campo);
    }
    const auto valor = j.at(campo).get<std::int64_t>();
    if (valor > maximo || valor < -maximo) {
        throw ErroProtocolo(std::string("campo fora do limite: ") + campo);
    }
    return static_cast<std::int32_t>(valor);
}

nucleo::TamanhoTerminal tamanhoDe(const json& j) {
    const nucleo::TamanhoTerminal t{static_cast<std::uint16_t>(inteiro(j, "colunas", nucleo::maximoDimensao)),
                                    static_cast<std::uint16_t>(inteiro(j, "linhas", nucleo::maximoDimensao))};
    if (!nucleo::tamanhoValido(t)) {
        throw ErroProtocolo("tamanho de terminal inválido");
    }
    return t;
}

Modificadores modificadoresDe(const json& j) {
    Modificadores m;
    if (const auto it = j.find("modificadores"); it != j.end() && it->is_array()) {
        for (const auto& item : *it) {
            const std::string nome = item.is_string() ? item.get<std::string>() : "";
            m.ctrl = m.ctrl || nome == "ctrl";
            m.alt = m.alt || nome == "alt";
            m.shift = m.shift || nome == "shift";
        }
    }
    return m;
}

void lerTeclar(const json& j, Pedido& p) {
    p.texto = texto(j, "texto", maximoTexto, false);
    p.tecla = texto(j, "tecla", 32, false);
    p.modificadores = modificadoresDe(j);
    if (p.texto.empty() == p.tecla.empty()) {
        throw ErroProtocolo("teclar precisa de texto ou de tecla, não dos dois");
    }
}

void lerRolar(const json& j, Pedido& p) {
    if (const auto it = j.find("fim"); it != j.end()) {
        p.fim = it->is_boolean() && it->get<bool>();
    }
    if (p.fim == j.contains("linhas")) {
        throw ErroProtocolo("rolar precisa de linhas ou de fim, não dos dois");
    }
    if (!p.fim) {
        p.linhas = inteiroComSinal(j, "linhas", maximoRolagem);
    }
}

void lerBuscar(const json& j, Pedido& p) {
    p.texto = texto(j, "texto", maximoBusca, true);
    if (const auto it = j.find("para_cima"); it != j.end()) {
        p.paraCima = !it->is_boolean() || it->get<bool>();
    }
}

std::string terminalDe(const json& j) {
    const auto id = texto(j, "terminal", 63, false);
    if (j.contains("terminal") && !nucleo::hostValido(id)) {
        throw ErroProtocolo("identidade de terminal inválida");
    }
    return id;
}

void lerCampos(const json& j, Pedido& p) {
    switch (p.tipo) {
    case TipoPedido::Ola:
        p.versao = static_cast<int>(inteiro(j, "versao", 1000));
        return;
    case TipoPedido::Encerrar:
        return;
    case TipoPedido::AbrirSessao:
        p.missao = texto(j, "missao", 64, true);
        p.terminal = terminalDe(j);
        p.tamanho = tamanhoDe(j);
        return;
    case TipoPedido::Validar:
        if (j.contains("sessao")) {
            p.sessao = inteiro(j, "sessao", std::numeric_limits<std::uint32_t>::max());
        }
        [[fallthrough]];
    case TipoPedido::Reiniciar:
        p.missao = texto(j, "missao", 64, true);
        return;
    case TipoPedido::Teclar:
        lerTeclar(j, p);
        break;
    case TipoPedido::Colar:
        p.texto = texto(j, "texto", maximoLinha, true);
        break;
    case TipoPedido::Redimensionar:
        p.tamanho = tamanhoDe(j);
        break;
    case TipoPedido::Rolar:
        lerRolar(j, p);
        break;
    case TipoPedido::Buscar:
        lerBuscar(j, p);
        break;
    case TipoPedido::Trecho:
        p.de = inteiro(j, "de", 1 << 24);
        p.ate = inteiro(j, "ate", 1 << 24);
        break;
    default:
        break;
    }
    p.sessao = inteiro(j, "sessao", std::numeric_limits<std::uint32_t>::max());
}

std::string hex(const nucleo::Cor& c) {
    std::array<char, 8> buffer{};
    std::snprintf(buffer.data(), buffer.size(), "#%02x%02x%02x", c.r, c.g, c.b);
    return buffer.data();
}

bool mesmoEstilo(const nucleo::Celula& a, const nucleo::Celula& b) {
    return a.estilo == b.estilo && a.frente == b.frente && a.fundo == b.fundo && a.largura == b.largura;
}

json trecho(const nucleo::Celula& celula, std::size_t coluna) {
    json t{{"c", coluna}, {"t", ""}};
    if (!celula.frente.padrao) {
        t["f"] = hex(celula.frente);
    }
    if (!celula.fundo.padrao) {
        t["b"] = hex(celula.fundo);
    }
    if (celula.estilo != 0) {
        t["e"] = celula.estilo;
    }
    if (celula.largura == 2) {
        t["l"] = 2;
    }
    return t;
}

// Junta células vizinhas com o mesmo estilo; células em branco sem cor de fundo não viram trecho.
json trechosDaLinha(const std::vector<nucleo::Celula>& linha) {
    json trechos = json::array();
    const nucleo::Celula* anterior = nullptr;
    for (std::size_t coluna = 0; coluna < linha.size(); ++coluna) {
        const nucleo::Celula& c = linha[coluna];
        if (c.largura == 0) {
            continue; // continuação de caractere largo: já está no trecho anterior
        }
        const bool vazia = c.texto.empty() && c.fundo.padrao && (c.estilo & nucleo::inverso) == 0;
        if (vazia) {
            anterior = nullptr;
            continue;
        }
        if (anterior == nullptr || !mesmoEstilo(*anterior, c) || c.largura == 2) {
            trechos.push_back(trecho(c, coluna));
        }
        trechos.back()["t"] = trechos.back()["t"].get<std::string>() + (c.texto.empty() ? " " : c.texto);
        anterior = c.largura == 2 ? nullptr : &c;
    }
    return trechos;
}

} // namespace

Pedido interpretarPedido(std::string_view linha) {
    if (linha.size() > maximoLinha) {
        throw ErroProtocolo("mensagem grande demais");
    }
    const json j = json::parse(linha, nullptr, false);
    if (j.is_discarded() || !j.is_object()) {
        throw ErroProtocolo("mensagem não é um objeto JSON");
    }
    Pedido p;
    p.tipo = tipoDe(j);
    lerCampos(j, p);
    return p;
}

std::string mensagemOla(std::string_view versaoLabd) {
    return json{{"tipo", "ola"}, {"versao", versaoProtocolo}, {"labd", versaoLabd}, {"encerramento", true}}.dump();
}

std::string mensagemSessaoAberta(std::uint32_t sessao, const ContextoMissao& contexto, nucleo::TamanhoTerminal t,
                                std::string_view missao) {
    json resposta{{"tipo", "sessao_aberta"}, {"sessao", sessao},
                  {"host", contexto.host}, {"titulo", contexto.titulo},
                  {"objetivos", contexto.objetivos}, {"validavel", contexto.validavel}, {"dicas", contexto.dicas},
                  {"colunas", t.colunas}, {"linhas", t.linhas}};
    if (!missao.empty()) {
        resposta["missao"] = missao;
    }
    if (!contexto.terminal.empty()) {
        resposta["terminal"] = contexto.terminal;
        resposta["usuario"] = contexto.usuario;
        resposta["papel"] = contexto.papel;
    }
    return resposta.dump();
}

std::string mensagemSessaoEncerrada(std::uint32_t sessao, int codigo) {
    return json{{"tipo", "sessao_encerrada"}, {"sessao", sessao}, {"codigo", codigo}}.dump();
}

std::string mensagemBusca(std::uint32_t sessao, std::string_view termo, const nucleo::ResultadoBusca& o) {
    return json{{"tipo", "busca"},        {"sessao", sessao}, {"texto", termo},        {"linha", o.linha},
                {"coluna", o.coluna},     {"comprimento", o.comprimento},              {"indice", o.indice},
                {"total", o.total}}
        .dump(-1, ' ', false, json::error_handler_t::replace);
}

std::string mensagemTrecho(std::uint32_t sessao, std::uint64_t de, const std::vector<std::string>& linhas) {
    return json{{"tipo", "trecho"}, {"sessao", sessao}, {"de", de}, {"linhas", linhas}}.dump(-1, ' ', false,
                                                                                            json::error_handler_t::replace);
}

std::string mensagemErro(std::string_view motivo, std::uint32_t sessao, std::string_view terminal) {
    json resposta{{"tipo", "erro"}, {"motivo", motivo}};
    if (!terminal.empty()) {
        resposta["terminal"] = terminal;
    }
    if (sessao != 0) {
        resposta["sessao"] = sessao;
    }
    return resposta.dump(-1, ' ', false, json::error_handler_t::replace);
}

std::string mensagemValidacao(std::string_view missao, const EstadoMissao& estado,
                              std::uint32_t sessao, std::uint32_t revisao) {
    json resposta{{"tipo", "validacao"}, {"missao", missao}, {"objetivos", estado.objetivos},
                  {"completa", estado.completa}, {"revisao", revisao}};
    if (sessao != 0) {
        resposta["sessao"] = sessao;
    }
    if (!estado.observados.empty()) {
        resposta["observados"] = estado.observados;
    }
    resposta["sondas"] = estado.sondas;
    if (!estado.erroCheckpoint.empty()) {
        resposta["erro_checkpoint"] = estado.erroCheckpoint;
    }
    if (estado.checkpointPendente) {
        resposta["checkpoint_pendente"] = true;
    }
    return resposta.dump(-1, ' ', false, json::error_handler_t::replace);
}

std::string mensagemFalhaAutosave(std::string_view motivo) {
    return json{{"tipo", "falha_autosave"}, {"motivo", motivo}}.dump();
}

std::string mensagemMissaoReiniciada(std::string_view missao) {
    return json{{"tipo", "missao_reiniciada"}, {"missao", missao}}.dump();
}

namespace {

json cabecalhoGrade(std::uint32_t sessao, std::uint64_t revisao, const nucleo::Grade& grade) {
    const json cursor{{"coluna", grade.cursor.coluna}, {"linha", grade.cursor.linha}, {"visivel", grade.cursor.visivel}};
    const json rolagem{{"total", grade.rolagem.total},
                       {"deslocamento", grade.rolagem.deslocamento},
                       {"visivel", grade.rolagem.visivel}};
    json mensagem{{"tipo", "grade"},  {"sessao", sessao},
                  {"revisao", revisao}, {"colunas", grade.tamanho.colunas},
                  {"linhas", grade.tamanho.linhas}, {"cursor", cursor},
                  {"rolagem", rolagem}};
    if (grade.alternativa) {
        mensagem["alternativa"] = true;
    }
    return mensagem;
}

} // namespace

std::string mensagemGrade(std::uint32_t sessao, std::uint64_t revisao, const nucleo::Grade& grade) {
    json linhas = json::array();
    for (const auto& linha : grade.linhas) {
        linhas.push_back(trechosDaLinha(linha));
    }
    json mensagem = cabecalhoGrade(sessao, revisao, grade);
    mensagem["conteudo"] = std::move(linhas);
    // UTF-8 inválido vindo do programa não derruba o labd: vira U+FFFD.
    return mensagem.dump(-1, ' ', false, json::error_handler_t::replace);
}

std::string mensagemGradeIncremental(std::uint32_t sessao, std::uint64_t revisao, const nucleo::Grade& grade,
                                     const std::optional<nucleo::Grade>& anterior) {
    if (!anterior || anterior->tamanho != grade.tamanho || anterior->linhas.size() != grade.linhas.size()) {
        return mensagemGrade(sessao, revisao, grade);
    }
    json alteradas = json::array();
    for (std::size_t i = 0; i < grade.linhas.size(); ++i) {
        if (grade.linhas[i] != anterior->linhas[i]) {
            alteradas.push_back(json{{"i", i}, {"t", trechosDaLinha(grade.linhas[i])}});
        }
    }
    if (!grade.linhas.empty() && alteradas.size() * 2 >= grade.linhas.size()) {
        return mensagemGrade(sessao, revisao, grade);
    }
    json mensagem = cabecalhoGrade(sessao, revisao, grade);
    mensagem["alteradas"] = std::move(alteradas);
    return mensagem.dump(-1, ' ', false, json::error_handler_t::replace);
}

} // namespace th::protocolo
