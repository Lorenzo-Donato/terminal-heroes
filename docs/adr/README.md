# Registros de decisão de arquitetura (ADR)

Cada arquivo registra uma decisão: o contexto, o que foi decidido, as alternativas e as consequências. O formato está em [0000-modelo.md](0000-modelo.md) e o processo em [0001](0001-registrar-decisoes.md).

| Nº | Decisão | Status |
|---|---|---|
| [0001](0001-registrar-decisoes.md) | Registrar decisões de arquitetura em ADRs | aceito |
| [0002](0002-godot-mais-labd.md) | Godot 4.7 no frontend e um processo C++20 separado (labd) | aceito |
| [0003](0003-libghostty-vt.md) | Emular o terminal com libghostty-vt | aceito |
| [0004](0004-podman-primeiro-qemu-depois.md) | Podman rootless primeiro, QEMU depois da vertical slice | aceito |
| [0005](0005-shell-nunca-no-host.md) | O shell do jogador nunca roda no host | aceito |
| [0006](0006-validacao-por-estado-de-fora.md) | Validar missões pelo estado real, de fora da sessão do jogador | aceito |
| [0007](0007-arquitetura-hexagonal-e-fitness.md) | labd em camadas com portas e adaptadores, vigiado por fitness functions | aceito |
| [0008](0008-sessoes-por-pty-no-labd.md) | Sessões de terminal por PTY no labd | aceito |
| [0009](0009-protocolo-por-stdio.md) | Protocolo local pelo stdio do labd, com nlohmann/json | aceito |
| [0010](0010-disco-e-dono-do-laboratorio.md) | Raiz só leitura com cota em tmpfs, Podman rootless conferido e rótulo antes de mexer | proposto |
| [0011](0011-labd-no-wsl.md) | No Windows, o labd roda dentro do WSL | proposto |
| [0012](0012-distribuicao-por-release.md) | Distribuição por release no GitHub, com um instalador que também atualiza | proposto |

## Como propor um novo

1. Copie `0000-modelo.md` para o próximo número livre.
2. Preencha com status `proposto` e abra o PR junto com a mudança (ou antes dela).
3. Ao aceitar, mude o status. Para revogar uma decisão, escreva um ADR novo e marque o antigo como `substituído por`.
