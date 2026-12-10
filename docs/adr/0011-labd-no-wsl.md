# 0011. No Windows, o labd roda dentro do WSL

- **Status:** proposto
- **Data:** 2026-12-09

## Contexto

O labd depende de POSIX (PTY, `fork`/`exec`) e do Podman rootless. No Windows, a Godot procurava um executável que não existe, e o terminal do jogo não abria.

## Decisão

- No Windows, a Godot inicia `wsl.exe --cd ~ --exec .local/share/terminal-heroes/labd servir`. O protocolo continua sendo JSON Lines por stdin/stdout ([ADR 0009](0009-protocolo-por-stdio.md)), e os argumentos continuam sendo um vetor, sem shell.
- `tools/windows/preparar.cmd` prepara o WSL: instala as dependências, compila o labd no disco do Linux e constrói a imagem. Recusa rodar como root.
- O instalador escolhe a distribuição: a padrão do WSL, se for de uso geral, ou a primeira que não seja de outro programa (Docker Desktop, Rancher, Podman Desktop), e grava o nome em `%LOCALAPPDATA%\TerminalHeroes\wsl-distro`, que o jogo lê. Sem nenhuma de uso geral, instala o Ubuntu.
- `TH_WSL_DISTRO` escolhe a distribuição e `TH_LABD` troca o caminho (terminado em `.exe`, roda direto no Windows).

## Alternativas consideradas

- **Portar o labd para o Windows (ConPTY e Podman Machine):** o Podman Machine também usa o WSL, e seria um segundo adaptador para manter.
- **Docker:** o daemon roda como root, o que contraria o [ADR 0005](0005-shell-nunca-no-host.md).

## Consequências

- O jogador de Windows precisa do WSL 2 e da preparação, uma vez.
- O isolamento é o mesmo do Linux: o shell do jogador continua só dentro do contêiner rootless sem rede, e nunca roda no WSL em si.
