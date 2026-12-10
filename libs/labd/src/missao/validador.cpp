#include "missao/validador.hpp"

#include <algorithm>
#include <chrono>
#include <filesystem>
#include <set>
#include <sstream>
#include <string_view>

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

std::vector<std::string> caminhosVigiados(const Manifesto& manifesto) {
    std::vector<std::string> caminhos;
    for (const Objetivo& objetivo : manifesto.objetivos) {
        for (const Verificacao& v : objetivo.verificacoes) {
            if (!vigiada(v)) {
                continue;
            }
            for (std::size_t i = 1; i < v.passo.comando.size(); ++i) {
                const std::string& a = v.passo.comando[i];
                if (caminhoDoJogador(a) && std::find(caminhos.begin(), caminhos.end(), a) == caminhos.end()) {
                    caminhos.push_back(a);
                }
            }
        }
    }
    return caminhos;
}

// Caminhos que um link desvia, com uma só execução de realpath. Se ela falhar, todos contam como
// desviados: na dúvida, a verificação não passa.
std::set<std::string> caminhosDesviados(laboratorio::Laboratorio& lab, const Manifesto& manifesto) {
    const std::vector<std::string> caminhos = caminhosVigiados(manifesto);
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
    std::set<std::string> desviados;
    for (std::size_t i = 0; i < caminhos.size(); ++i) {
        if (!confiavel || resolvidos[i] != normalizado(caminhos[i])) {
            desviados.insert(caminhos[i]);
        }
    }
    return desviados;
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

bool conferir(laboratorio::Laboratorio& lab, const Verificacao& verificacao) {
    const nucleo::ResultadoProcesso r = lab.executar(execucaoDe(verificacao.passo, prazoVerificacao));
    if (r.estourouPrazo || r.saidaTruncada || r.codigo >= primeiroCodigoOperacional || r.codigo < 0) {
        return false; // na dúvida, não conta como cumprido (nem como "impedido")
    }
    if (verificacao.espera == Espera::Falha) {
        return r.codigo != 0;
    }
    return r.codigo == 0 && (!verificacao.saida || r.saida == *verificacao.saida);
}

ResultadoValidacao validar(laboratorio::Laboratorio& lab, const Manifesto& manifesto) {
    ResultadoValidacao resultado;
    bool todos = true;
    const std::set<std::string> desviados = caminhosDesviados(lab, manifesto);
    for (const Objetivo& objetivo : manifesto.objetivos) {
        bool cumprido = !objetivo.verificacoes.empty();
        for (const Verificacao& v : objetivo.verificacoes) {
            cumprido = cumprido && !usaDesviado(v, desviados) && conferir(lab, v);
        }
        resultado.objetivos.push_back(cumprido);
        todos = todos && cumprido;
    }
    resultado.completa = todos && manifesto.validavel();
    return resultado;
}

} // namespace th::missao
