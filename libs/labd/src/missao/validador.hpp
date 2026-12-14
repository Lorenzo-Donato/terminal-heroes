#pragma once

#include "laboratorio/laboratorio.hpp"
#include "missao/manifesto.hpp"

#include <vector>

// Prepara o estado inicial e confere os objetivos de uma missão (ADR 0006). Cada verificação é um
// processo próprio no laboratório (podman exec --user <identidade>), fora da sessão do jogador, e
// confere o acesso efetivo: quem deve conseguir consegue, quem não deve continua impedido.
//
// Verificações como root não seguem links do jogador: antes de conferir, um só `realpath -m` resolve os
// caminhos das áreas graváveis que elas usam, e um caminho que um link desvia (por exemplo
// /srv/backup/diario.txt apontando para o gabarito) reprova a verificação. Assim o root do validador
// não vira um ajudante confuso que lê o que o jogador escolher. "segue_links": true libera uma
// verificação que precisa olhar o próprio link.
namespace th::missao {

struct ResultadoValidacao {
    std::vector<bool> objetivos; // um por objetivo do manifesto
    bool completa = false;       // todos cumpridos (e a missão é validável)
    std::vector<bool> observados; // falso quando não foi possível verificar o objetivo
    std::map<std::string, bool> sondas; // só inclui leituras conclusivas
};

// Roda os passos de preparação em ordem. Lança laboratorio::ErroLaboratorio se algum falhar.
void preparar(laboratorio::Laboratorio& lab, const Manifesto& manifesto);

[[nodiscard]] bool conferir(laboratorio::Laboratorio& lab, const Verificacao& verificacao);
[[nodiscard]] ResultadoValidacao validar(laboratorio::Laboratorio& lab, const Manifesto& manifesto,
                                         bool incluirAoVivo = true);

} // namespace th::missao
