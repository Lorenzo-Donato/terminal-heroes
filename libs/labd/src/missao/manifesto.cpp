#include "missao/manifesto.hpp"

#include "nucleo/identificadores.hpp"

#include <nlohmann/json.hpp>

#include <algorithm>
#include <utility>

namespace th::missao {
namespace {

using json = nlohmann::json;

constexpr int versaoManifesto = 1;
constexpr std::size_t maximoTexto = 4096;
constexpr std::size_t maximoEntrada = 64 * 1024;
constexpr std::size_t maximoItens = 64;

void exigirVersaoSuportada(const json& j) {
    if (const auto it = j.find("versao"); it != j.end() && (!it->is_number() || *it != versaoManifesto)) {
        throw ErroManifesto("versão de manifesto não suportada");
    }
}

std::string texto(const json& j, const char* campo, bool obrigatorio = true, std::size_t maximo = maximoTexto) {
    const auto it = j.find(campo);
    if (it == j.end()) {
        if (obrigatorio) {
            throw ErroManifesto(std::string("manifesto sem o campo ") + campo);
        }
        return {};
    }
    if (!it->is_string() || it->get_ref<const std::string&>().size() > maximo) {
        throw ErroManifesto(std::string("campo inválido no manifesto: ") + campo);
    }
    return it->get<std::string>();
}

const json& lista(const json& j, const char* campo) {
    static const json vazia = json::array();
    const auto it = j.find(campo);
    if (it == j.end()) {
        return vazia;
    }
    if (!it->is_array() || it->size() > maximoItens) {
        throw ErroManifesto(std::string("campo deve ser uma lista curta: ") + campo);
    }
    return *it;
}

Passo passoDe(const json& j) {
    if (!j.is_object()) {
        throw ErroManifesto("passo do manifesto deve ser um objeto");
    }
    Passo p{texto(j, "como"), {}, texto(j, "entrada", false, maximoEntrada)};
    if (!nucleo::usuarioValido(p.como)) {
        throw ErroManifesto("usuário inválido no manifesto: " + p.como);
    }
    for (const json& argumento : lista(j, "comando")) {
        if (!argumento.is_string()) {
            throw ErroManifesto("argumento de comando deve ser texto");
        }
        p.comando.push_back(argumento.get<std::string>());
    }
    if (p.comando.empty() || p.comando.front().empty() || p.comando.front().front() == '-') {
        throw ErroManifesto("comando vazio ou inválido no manifesto");
    }
    return p;
}

bool opcao(const json& j, const char* campo) {
    const auto it = j.find(campo);
    if (it == j.end()) {
        return false;
    }
    if (!it->is_boolean()) {
        throw ErroManifesto(std::string(campo) + " deve ser true ou false");
    }
    return it->get<bool>();
}

Verificacao verificacaoDe(const json& j) {
    Verificacao v{passoDe(j), Espera::Sucesso, std::nullopt, false, false};
    const std::string espera = texto(j, "espera");
    if (espera == "falha") {
        v.espera = Espera::Falha;
    } else if (espera != "sucesso") {
        throw ErroManifesto("espera deve ser sucesso ou falha");
    }
    if (j.contains("saida")) {
        v.saida = texto(j, "saida", true, maximoEntrada);
    }
    v.segueLinks = opcao(j, "segue_links");
    v.aoVivo = opcao(j, "ao_vivo");
    return v;
}

std::vector<TerminalMissao> terminaisDe(const json& j) {
    std::vector<TerminalMissao> terminais;
    const json& listaTerminais = lista(j, "terminais");
    if (j.contains("terminais") && (listaTerminais.empty() || listaTerminais.size() > 4)) {
        throw ErroManifesto("declare de um a quatro terminais por missão");
    }
    for (const json& item : listaTerminais) {
        TerminalMissao terminal{texto(item, "id"), texto(item, "usuario"), texto(item, "papel")};
        if (!nucleo::hostValido(terminal.id) || !nucleo::usuarioValido(terminal.usuario) ||
            terminal.usuario == "root" || terminal.papel.empty()) {
            throw ErroManifesto("terminal inválido no manifesto: " + terminal.id);
        }
        if (std::any_of(terminais.begin(), terminais.end(), [&terminal](const auto& outro) { return outro.id == terminal.id; })) {
            throw ErroManifesto("dois terminais com a identidade " + terminal.id);
        }
        terminais.push_back(std::move(terminal));
    }
    return terminais;
}

std::map<std::string, Verificacao> sondasDe(const json& j) {
    std::map<std::string, Verificacao> sondas;
    for (const json& item : lista(j, "sondas")) {
        const auto id = texto(item, "id");
        if (!nucleo::hostValido(id) || !sondas.emplace(id, verificacaoDe(item)).second) {
            throw ErroManifesto("identidade de sonda inválida ou duplicada: " + id);
        }
    }
    return sondas;
}

Objetivo objetivoDe(const json& j) {
    if (j.is_string()) {
        return {j.get<std::string>(), {}};
    }
    if (!j.is_object()) {
        throw ErroManifesto("objetivo deve ser texto ou objeto");
    }
    Objetivo o{texto(j, "texto"), {}};
    for (const json& v : lista(j, "verificacoes")) {
        o.verificacoes.push_back(verificacaoDe(v));
    }
    return o;
}

} // namespace

bool Manifesto::validavel() const noexcept {
    return !objetivos.empty() &&
           std::all_of(objetivos.begin(), objetivos.end(), [](const Objetivo& o) { return !o.verificacoes.empty(); });
}

TerminalMissao perfilTerminal(const Manifesto& manifesto, std::string_view id) {
    if (manifesto.terminais.empty() && (id.empty() || id == "crt")) {
        return {"crt", manifesto.usuario, {}};
    }
    const auto terminal = std::find_if(manifesto.terminais.begin(), manifesto.terminais.end(),
                                      [id](const auto& perfil) { return perfil.id == id; });
    if (terminal == manifesto.terminais.end()) {
        throw ErroManifesto("terminal indisponível para a missão " + manifesto.nome);
    }
    return *terminal;
}

Manifesto lerManifesto(std::string_view conteudo) {
    const json j = json::parse(conteudo, nullptr, false);
    if (j.is_discarded() || !j.is_object()) {
        throw ErroManifesto("manifesto não é um objeto JSON");
    }
    exigirVersaoSuportada(j);
    Manifesto m{texto(j, "nome"), texto(j, "laboratorio"), texto(j, "usuario"), texto(j, "host"), texto(j, "titulo"),
                {}, {}, {}};
    if (m.nome.empty() || m.nome.size() > 64 || !nucleo::nomeLaboratorioValido(m.laboratorio) ||
        !nucleo::usuarioValido(m.usuario) || !nucleo::hostValido(m.host)) {
        throw ErroManifesto("nome, laboratório, usuário ou host inválido no manifesto " + m.nome);
    }
    for (const json& p : lista(j, "preparacao")) {
        m.preparacao.push_back(passoDe(p));
    }
    for (const json& o : lista(j, "objetivos")) {
        m.objetivos.push_back(objetivoDe(o));
    }
    for (const json& dica : lista(j, "dicas")) {
        if (!dica.is_string() || dica.get_ref<const std::string&>().size() > maximoTexto) {
            throw ErroManifesto("dica deve ser um texto curto");
        }
        m.dicas.push_back(dica.get<std::string>());
    }
    m.terminais = terminaisDe(j);
    m.sondas = sondasDe(j);
    m.validacaoEmLote = opcao(j, "validacao_em_lote");
    if (m.objetivos.empty()) {
        throw ErroManifesto("manifesto sem objetivos: " + m.nome);
    }
    return m;
}

} // namespace th::missao
