#include "missao/validador.hpp"

#include <algorithm>
#include <chrono>
#include <filesystem>
#include <optional>
#include <set>
#include <sstream>
#include <string_view>
#include <utility>

namespace th::missao {
namespace {

using namespace std::chrono_literals;

constexpr auto prazoPreparo = 30s;
constexpr auto prazoVerificacao = 5s;
// 125: o próprio podman falhou; 126 e 127: o comando não pôde rodar; acima de 128: morto por sinal.
// Nenhum deles diz se a identidade consegue ou não: a verificação não chegou a acontecer.
constexpr int primeiroCodigoOperacional = 125;

// Áreas em que o jogador grava (e pode criar links).
constexpr std::string_view areasDoJogador[] = {"/home/", "/srv/", "/tmp/", "/var/tmp/", "/run/"};

bool caminhoDoJogador(const std::string& argumento) {
    for (const std::string_view area : areasDoJogador) {
        if (argumento.rfind(area, 0) == 0) {
            return true;
        }
    }
    return false;
}

std::string normalizado(const std::string& caminho) {
    std::string s = std::filesystem::path(caminho).lexically_normal().string();
    while (s.size() > 1 && s.back() == '/') {
        s.pop_back();
    }
    return s;
}

bool vigiada(const Verificacao& v) { return v.passo.como == "root" && !v.segueLinks; }

void incluirCaminhos(const Verificacao& v, std::vector<std::string>& caminhos) {
    if (!vigiada(v)) {
        return;
    }
    for (std::size_t i = 1; i < v.passo.comando.size(); ++i) {
        const auto& arg = v.passo.comando[i];
        if (caminhoDoJogador(arg) && std::find(caminhos.begin(), caminhos.end(), arg) == caminhos.end()) {
            caminhos.push_back(arg);
        }
    }
}

std::vector<std::string> caminhosVigiados(const Manifesto& manifesto, bool incluirAoVivo) {
    std::vector<std::string> caminhos;
    for (const Objetivo& objetivo : manifesto.objetivos) {
        for (const Verificacao& v : objetivo.verificacoes) {
            if (incluirAoVivo || !v.aoVivo) {
                incluirCaminhos(v, caminhos);
            }
        }
    }
    for (const auto& [id, v] : manifesto.sondas) {
        if (incluirAoVivo || !v.aoVivo) {
            incluirCaminhos(v, caminhos);
        }
    }
    return caminhos;
}

struct Caminhos {
    std::set<std::string> desviados;
    bool confiavel = true;
};

// Uma única execução de realpath. Se falhar, interrompe as verificações que dependem dela.
Caminhos caminhosDesviados(laboratorio::Laboratorio& lab, const Manifesto& manifesto, bool incluirAoVivo) {
    const std::vector<std::string> caminhos = caminhosVigiados(manifesto, incluirAoVivo);
    if (caminhos.empty()) {
        return {};
    }
    std::vector<std::string> comando{"realpath", "-m", "--"};
    comando.insert(comando.end(), caminhos.begin(), caminhos.end());
    const nucleo::ResultadoProcesso r = lab.executar({"root", comando, {}, prazoVerificacao});
    std::vector<std::string> resolvidos;
    std::istringstream linhas(r.saida);
    for (std::string linha; std::getline(linhas, linha);) {
        resolvidos.push_back(linha);
    }
    const bool confiavel = r.sucesso() && !r.estourouPrazo && !r.saidaTruncada && resolvidos.size() == caminhos.size();
    Caminhos resultado{{}, confiavel};
    for (std::size_t i = 0; i < caminhos.size(); ++i) {
        if (!confiavel || resolvidos[i] != normalizado(caminhos[i])) {
            resultado.desviados.insert(caminhos[i]);
        }
    }
    return resultado;
}

bool usaDesviado(const Verificacao& v, const std::set<std::string>& desviados) {
    if (desviados.empty() || !vigiada(v)) {
        return false;
    }
    return std::any_of(v.passo.comando.begin() + 1, v.passo.comando.end(),
                       [&](const std::string& a) { return desviados.count(a) > 0; });
}

laboratorio::Execucao execucaoDe(const Passo& passo, std::chrono::milliseconds prazo) {
    return {passo.como, passo.comando, passo.entrada, prazo};
}

} // namespace

void preparar(laboratorio::Laboratorio& lab, const Manifesto& manifesto) {
    for (const Passo& passo : manifesto.preparacao) {
        const nucleo::ResultadoProcesso r = lab.executar(execucaoDe(passo, prazoPreparo));
        if (!r.sucesso()) {
            throw laboratorio::ErroLaboratorio("preparar a missão " + manifesto.nome + " falhou em " +
                                               passo.comando.front() + " (código " + std::to_string(r.codigo) +
                                               "): " + r.erro.substr(0, 300));
        }
    }
}

namespace {

std::optional<bool> observar(laboratorio::Laboratorio& lab, const Verificacao& verificacao) {
    const nucleo::ResultadoProcesso r = lab.executar(execucaoDe(verificacao.passo, prazoVerificacao));
    if (r.estourouPrazo || r.saidaTruncada || r.codigo >= primeiroCodigoOperacional || r.codigo < 0) {
        return std::nullopt;
    }
    if (verificacao.espera == Espera::Falha) {
        return r.codigo != 0;
    }
    return r.codigo == 0 && (!verificacao.saida || r.saida == *verificacao.saida);
}

std::optional<bool> observarProtegido(laboratorio::Laboratorio& lab, const Verificacao& v, const Caminhos& caminhos) {
    if (usaDesviado(v, caminhos.desviados)) {
        return caminhos.confiavel ? std::optional<bool>(false) : std::nullopt;
    }
    return observar(lab, v);
}

// As verificações curtas de uma mesma conta compartilham o custo de um podman exec.
// Os argumentos do manifesto chegam como parâmetros posicionais, separados do código do shell.
using Lote = std::map<const Verificacao*, std::optional<bool>>;

bool elegivelParaLote(const Verificacao& v, std::string_view conta, const Caminhos& caminhos, bool incluirAoVivo) {
    if (!incluirAoVivo && v.aoVivo) {
        return false;
    }
    if (v.passo.como != conta || !v.passo.entrada.empty() || v.saida.has_value()) {
        return false;
    }
    return !usaDesviado(v, caminhos.desviados);
}

std::vector<const Verificacao*> verificacoesDoLote(const Manifesto& manifesto, std::string_view conta,
                                                   const Caminhos& caminhos, bool incluirAoVivo) {
    std::vector<const Verificacao*> verificacoes;
    for (const auto& objetivo : manifesto.objetivos) {
        for (const auto& v : objetivo.verificacoes) {
            if (elegivelParaLote(v, conta, caminhos, incluirAoVivo)) {
                verificacoes.push_back(&v);
            }
        }
    }
    for (const auto& [id, v] : manifesto.sondas) {
        if (elegivelParaLote(v, conta, caminhos, incluirAoVivo)) {
            verificacoes.push_back(&v);
        }
    }
    if (verificacoes.size() < 2 || verificacoes.size() > 32) {
        return {};
    }
    return verificacoes;
}

std::vector<std::string> comandoDoLote(const std::vector<const Verificacao*>& verificacoes) {
    std::vector<std::string> argumentos{"sh", "-c", "", "validar"};
    std::string script;
    for (const auto* v : verificacoes) {
        script += "timeout -k 0.1 0.5";
        for (const auto& argumento : v->passo.comando) {
            script += " \"${" + std::to_string(argumentos.size() - 3) + "}\"";
            argumentos.push_back(argumento);
        }
        script += " </dev/null >/dev/null 2>&1\n"
                  "case $? in 0) printf 1;; 12[4-9]|1[3-9][0-9]|2[0-9][0-9]) printf '?';; *) printf 0;; esac\n";
    }
    argumentos[2] = std::move(script);
    return argumentos;
}

void executarLote(laboratorio::Laboratorio& lab, const std::string& conta,
                  const std::vector<const Verificacao*>& verificacoes, Lote& resultado) {
    if (verificacoes.empty()) {
        return;
    }
    const auto r = lab.executar({conta, comandoDoLote(verificacoes), {}, prazoVerificacao});
    const bool conclusivo = r.sucesso() && !r.estourouPrazo && !r.saidaTruncada &&
                            r.saida.size() == verificacoes.size() &&
                            r.saida.find_first_not_of("01?") == std::string::npos;
    for (std::size_t i = 0; i < verificacoes.size(); ++i) {
        const auto* v = verificacoes[i];
        auto observado = conclusivo && r.saida[i] != '?'
            ? std::optional<bool>((r.saida[i] == '1') == (v->espera == Espera::Sucesso))
            : std::nullopt;
        resultado.emplace(v, observado);
    }
}

Lote observarEmLote(laboratorio::Laboratorio& lab, const Manifesto& manifesto, const Caminhos& caminhos,
                    bool incluirAoVivo) {
    Lote resultado;
    if (manifesto.usuario != "root") {
        executarLote(lab, manifesto.usuario,
                     verificacoesDoLote(manifesto, manifesto.usuario, caminhos, incluirAoVivo), resultado);
    }
    if (caminhos.confiavel) {
        executarLote(lab, "root", verificacoesDoLote(manifesto, "root", caminhos, incluirAoVivo), resultado);
    }
    return resultado;
}

template <class Observar>
std::optional<bool> observarObjetivo(const Objetivo& objetivo, const Observar& observarVerificacao,
                                     bool incluirAoVivo) {
    for (const Verificacao& v : objetivo.verificacoes) {
        if (!incluirAoVivo && v.aoVivo) {
            continue;
        }
        if (const auto aprovado = observarVerificacao(v); aprovado != true) {
            return aprovado;
        }
    }
    return objetivo.verificacoes.empty() ? std::nullopt : std::optional<bool>(true);
}

} // namespace

bool conferir(laboratorio::Laboratorio& lab, const Verificacao& verificacao) {
    return observar(lab, verificacao).value_or(false);
}

ResultadoValidacao validar(laboratorio::Laboratorio& lab, const Manifesto& manifesto, bool incluirAoVivo) {
    ResultadoValidacao resultado;
    const Caminhos caminhos = caminhosDesviados(lab, manifesto, incluirAoVivo);
    const Lote lote = manifesto.validacaoEmLote ? observarEmLote(lab, manifesto, caminhos, incluirAoVivo) : Lote{};
    const auto observarVerificacao = [&lab, &caminhos, &lote](const Verificacao& v) {
        const auto observada = lote.find(&v);
        return observada == lote.end() ? observarProtegido(lab, v, caminhos) : observada->second;
    };
    for (const Objetivo& objetivo : manifesto.objetivos) {
        const auto observado = observarObjetivo(objetivo, observarVerificacao, incluirAoVivo);
        resultado.objetivos.push_back(observado.value_or(false));
        resultado.observados.push_back(observado.has_value());
    }
    for (const auto& [id, v] : manifesto.sondas) {
        if (!incluirAoVivo && v.aoVivo) {
            continue;
        }
        if (const auto observado = observarVerificacao(v); observado.has_value()) {
            resultado.sondas.emplace(id, *observado);
        }
    }
    resultado.completa = manifesto.validavel() &&
        std::all_of(resultado.objetivos.begin(), resultado.objetivos.end(), [](bool feito) { return feito; });
    return resultado;
}

} // namespace th::missao
