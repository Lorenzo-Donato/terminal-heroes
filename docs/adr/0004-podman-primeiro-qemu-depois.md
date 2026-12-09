# 0004. Laboratório em Podman rootless primeiro, QEMU depois da vertical slice

- **Status:** aceito
- **Data:** 2026-12-09

## Contexto

O documento de visão prevê contêineres e VMs QEMU/KVM. A primeira missão (The Permission Gate) só precisa de usuários, grupos, arquivos e permissões. Missões de systemd, boot, kernel e rede completa precisam de VM. O desenvolvimento acontece no Arch Linux, e o Windows 11 é a segunda plataforma.

## Decisão

- **M1 a M5:** backend único em Podman rootless no Linux, com imagem Debian slim versionada, sem rede, sem volumes do host, com limites de memória, CPU e processos e `no-new-privileges`.
- **M6:** backend QEMU headless com disco qcow2 sobre imagem-base somente leitura, QMP em socket privado do labd e sessão do jogador por SSH ou PTY dentro do convidado. O console serial fica reservado para boot e resgate, porque não transmite o tamanho da janela.
- **Windows:** depois da VM no Linux, com QEMU + WHPX como backend único. Podman no Windows já roda dentro de uma VM WSL2 e não traz vantagem.
- **Dependência de POSIX hoje:** o labd só compila adaptadores POSIX (`processo/executor_posix`, `processo/pty_posix`, `fork`/`execvp`, `openpty`). O núcleo e as portas não dependem disso. Para o Windows faltam um executor com `CreateProcess` e um terminal com ConPTY atrás das mesmas portas (`ExecutorDeProcessos`, `AbridorDeTerminais`), mais o backend QEMU + WHPX. Até lá, no Windows o jogo roda dentro do WSL2.

Ambos os backends implementam a mesma interface no labd.

## Alternativas consideradas

- **VM desde o início:** boot, imagens e QMP atrasariam a vertical slice em semanas sem necessidade pedagógica.
- **Bubblewrap:** leve, mas sem imagem própria e sem usuários isolados do host, o que complica a missão de permissões.

## Consequências

A Silent Radio (systemd) e as missões de boot e rede só entram depois do M6. O labd não pode assumir nada específico do Podman fora do backend.
