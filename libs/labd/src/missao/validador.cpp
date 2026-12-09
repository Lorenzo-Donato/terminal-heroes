#include "missao/validador.hpp"

#include <chrono>

namespace th::missao {
namespace {

using namespace std::chrono_literals;

constexpr auto prazoPreparo = 30s;
constexpr auto prazoVerificacao = 5s;
// 125: o próprio podman falhou; 126 e 127: o comando não pôde rodar; acima de 128: morto por sinal.
// Nenhum deles diz se a identidade consegue ou não: a verificação não chegou a acontecer.
constexpr int primeiroCodigoOperacional = 125;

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
    for (const Objetivo& objetivo : manifesto.objetivos) {
        bool cumprido = !objetivo.verificacoes.empty();
        for (const Verificacao& v : objetivo.verificacoes) {
            cumprido = cumprido && conferir(lab, v);
        }
        resultado.objetivos.push_back(cumprido);
        todos = todos && cumprido;
    }
    resultado.completa = todos && manifesto.validavel();
    return resultado;
}

} // namespace th::missao
