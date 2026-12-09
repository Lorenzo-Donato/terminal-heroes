# 0008. Sessões de terminal por PTY no labd

- **Status:** aceito
- **Data:** 2026-12-09

## Contexto

No M1 cada comando rodava num `podman exec` separado, então o estado do shell não persistia: `cd estacao` num comando e `pwd` no seguinte voltavam para a home. Um jogo que ensina `cd`, `cd ..`, Ctrl+C, `less` e `nano` precisa de um shell vivo, com terminal de verdade. O [ADR 0003](0003-libghostty-vt.md) já define que o labd é quem lê o PTY e alimenta a libghostty-vt.

## Decisão

- Duas portas novas em `nucleo/terminal.hpp`: `AbridorDeTerminais` (abre um processo ligado a um terminal novo) e `CanalTerminal` (escrever teclas, ler saída, redimensionar, encerrar).
- O adaptador POSIX `processo/pty_posix` usa `posix_openpt`. O filho vira líder de sessão com o PTY como terminal de controle, para que Ctrl+C, Ctrl+Z e SIGWINCH funcionem. Encerrar manda SIGHUP ao grupo e, depois de 500 ms, SIGKILL.
- `Laboratorio::abrirSessao(usuario, tamanho)` abre `podman exec --interactive --tty --user=<u> --env=TERM=xterm-256color <lab> bash --login`. O PTY do host é só o terminal do `podman exec`, e o shell roda dentro do laboratório ([ADR 0005](0005-shell-nunca-no-host.md)).
- `labd lab sessao <nome> <usuário>` liga o terminal de quem rodou o labd ao canal, em modo bruto. Serve para jogar e testar sem a Godot. A Godot vai usar o protocolo local, não isto.
- O host do laboratório passa a ser `antarctica` (`penguin@antarctica:~$`), validado como rótulo DNS.

## Alternativas consideradas

- **`forkpty()`:** faz o mesmo, mas fica em `<pty.h>` no Linux e `<util.h>` no macOS. `posix_openpt` é POSIX e deixa explícito cada passo.
- **PTY dentro da Godot (GodotXterm):** recusado no ADR 0003, porque poria o processo do jogador sob o frontend.
- **Manter comandos avulsos e simular o `cd`:** quebraria a regra de validar pelo estado real e ensinaria um shell que não existe.

## Consequências

- Os testes `pty_posix` (processos locais) e `integracao_podman` (sessão real no laboratório) conferem `cd` persistente, tamanho e redimensionamento, Ctrl+C sem matar o shell e o código de saída do `exit`.
- O terminal descarta a entrada pendente ao gerar SIGINT. Os testes esperam o eco do `^C` antes de digitar de novo, e a Godot vai precisar do mesmo cuidado ao colar texto.
- A próxima etapa do M2 liga cada canal a uma instância da libghostty-vt e expõe a grade pelo protocolo local.
