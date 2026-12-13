# Terminal Heroes

[![testes](https://github.com/Lorenzo-Donato/terminal-heroes/actions/workflows/testes.yml/badge.svg)](https://github.com/Lorenzo-Donato/terminal-heroes/actions/workflows/testes.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

> *Every command is an adventure.*

Um RPG educacional de exploração em que pequenos pinguins aprendem Linux, Bash e administração de sistemas usando um Linux de verdade. Uma porta abre porque as permissões certas foram aplicadas, não porque o jogador digitou o comando esperado.

`penguin@antarctica:~$ whoami`

![Prancha de conceito](docs/referencias/prancha-conceito-2.png)

## Estado

O projeto concluiu o **M3 — The First Penguin**: o labd cria, reseta e destrói laboratórios Linux reais em contêineres Podman rootless e abre neles um terminal interativo de verdade, e a Godot já tem uma estação polar gerada por semente, onde o pinguim anda, colide com paredes e água e usa o CRT para abrir o terminal. O M4 trouxe o contexto: o CRT abre o terminal por cima da estação, acoplado ou em tela cheia, com o objetivo da missão vindo do labd. O M5, The Permission Gate, trouxe a primeira missão validada: o jogador corrige as permissões de um arquivo no laboratório, o labd confere de fora pelo acesso efetivo (permissão demais não passa), e a porta do servidor abre. Falta o playtest com alguém que nunca usou terminal. O plano completo está no [roadmap](docs/roadmap.md).

| Parte | Estado |
| --- | --- |
| ADRs, modelo de ameaças, direção de arte, auditoria dos sprites | Implementado |
| labd: laboratório Podman rootless (conferido) sem rede, com limites, cota de disco, reset e limpeza de órfãos; só mexe em contêineres com o rótulo do jogo | Implementado e testado contra Podman real |
| labd: execução de comandos como usuários específicos, com prazo e limite de saída | Implementado e testado |
| labd: sessão de terminal interativa (PTY) no laboratório, `labd lab sessao` | Implementado e testado contra Podman real |
| Imagem do laboratório (`environments/lab-debian`, Debian 13) | Implementado; construída no CI |
| Arquitetura em portas e adaptadores com 11 fitness functions no CI | Implementado e testado |
| Projeto Godot 4.7 com configuração de pixel art e tela inicial | Implementado, abre em modo headless |
| Terminal desenhado na Godot (libghostty-vt e protocolo local) | Implementado; testado de ponta a ponta no CI |
| Estação polar: cinco pinguins, movimento em 8 direções, câmera e colisão | Implementado; testado com física no CI |
| Mapa gerado por semente com os tilesets e objetos do PixelLab: ilha, salas, portas, CRT, NPC, servidor trancado | Implementado; testado em várias sementes no CI |
| Roteador de input, terminal acoplado ou em tela cheia sobre a estação, objetivo da missão vindo do labd | Implementado; testado no CI |
| Missões com validação | Who Am I?, The Forgotten Manual, A Home for Everything, Before the Storm, The Silent Radio e The Permission Gate |
| Máquinas virtuais QEMU, Windows | Planejado (M6) |

Referência rápida: o [guia do projeto](docs/guia/index.html) (regras, comandos, receitas, roadmap) e o [painel de arquitetura](docs/painel/arquitetura.html) (acoplamento, complexidade ciclomática, testes). São HTML: abra no navegador a partir do clone.

## A Vigília da Mina · Mine Watch

Em exploração, **T** leva da estação à Taberna das Duas Canecas, à Mina do Eco e de volta à estação. Nos interiores, **E** junto à escada também avança. Fale com Sol e Bruma. Às 18h elas se encontram para o chá. Cada ciclo tem 28 dias e o tempo do calendário só avança em exploração. O relógio do processo Linux continua correndo durante a leitura.

No CRT da mina, **E** abre a atividade opcional. Use **F1** para dicas, **F11** para ampliar o terminal e **F10** para ver os canos. O aquecedor acompanha o processo `sleep 600` de penguin. O checkpoint guarda os relatórios. Depois de restaurar, confira o estado do equipamento e inicie outro turno se necessário.

In exploration, press **T** to cycle through the station, Two Mugs Tavern and Echo Mine. Press **E** near the stairs or the mine computer. **F1** gives hints, **F11** expands the terminal and **F10** returns to the room. The heater follows a running `sleep 600` process. Your reports survive a restore. Meet Bruma and Sol for tea at 18:00.

## Arquitetura em uma frase

A Godot desenha o mundo e o terminal; um processo C++20 separado, o **labd**, cuida dos laboratórios Linux, das sessões e da validação. O shell do jogador nunca roda no computador do jogador, só dentro do laboratório. Detalhes em [visão geral](docs/arquitetura/visao-geral.md) e nos [ADRs](docs/adr/README.md).

## Instalar e jogar

Não precisa compilar nada nem instalar a Godot ([ADR 0012](docs/adr/0012-distribuicao-por-release.md)). O mesmo comando instala e atualiza, e só baixa o que mudou.

- **Windows 10/11:** baixe [Instalar-Terminal-Heroes.cmd](https://github.com/Lorenzo-Donato/terminal-heroes/releases/latest/download/Instalar-Terminal-Heroes.cmd) e abra. Se o WSL ainda não estiver instalado, ele instala, pede para reiniciar e criar o usuário do Ubuntu; rode de novo depois disso. Ou, no PowerShell: `irm https://github.com/Lorenzo-Donato/terminal-heroes/releases/latest/download/instalar.ps1 | iex`
- **Linux x86-64:** `curl -fsSL https://github.com/Lorenzo-Donato/terminal-heroes/releases/latest/download/instalar.sh | bash`

No Arch Linux, instale os pré-requisitos uma vez com `sudo pacman -S --needed podman curl unzip`. Rode o instalador e o jogo com seu usuário comum para usar o Podman rootless.

Para acompanhar a **main** com o jogo e o laboratório já compilados, instale o canal de teste.

- **Windows 10/11:** baixe e abra [Instalar-Terminal-Heroes-Dev.cmd](https://github.com/Lorenzo-Donato/terminal-heroes/releases/download/dev-main/Instalar-Terminal-Heroes-Dev.cmd). Ele instala ou atualiza e abre o jogo. O atalho **Atualizar Terminal Heroes** continua nesse canal. Para voltar à versão estável, execute o instalador estável acima.
- **Linux x86-64:**

```bash
curl -fsSL https://github.com/Lorenzo-Donato/terminal-heroes/releases/download/dev-main/instalar.sh | bash -s -- --main
```

A pré-release é atualizada depois que o CI passa na `main`. No Linux, `th` busca atualizações e abre o jogo. `th jogar` abre a versão local sem consultar o GitHub, `th versao` mostra a revisão instalada e `th atualizar --stable` volta ao canal estável. Caso `th` fique fora do seu `PATH`, execute `~/.local/bin/th`. O menu de aplicativos também tem atalhos para jogar e atualizar.

No Windows, o atalho **Terminal Heroes** abre a cópia instalada diretamente. A revisão do canal de teste aparece no instalador.

## Compilar o labd

Requisitos: CMake 3.20+ e um compilador C++20 (GCC 12+, Clang 15+ ou MSVC 2022).

```sh
cmake -S . -B build -DBUILD_TESTING=ON
cmake --build build --parallel
ctest --test-dir build --output-on-failure
./build/libs/labd/labd --diagnostico
```

Os testes têm rótulos: `ctest --test-dir build -L unidade`, `-L integracao` (precisa do Podman; sem ele é ignorado), `-L fumaca` e `-L fitness` (precisa de `pip install lizard==1.26.1`).

Para usar um laboratório na mão:

```sh
./build/libs/labd/labd imagem construir environments/lab-debian
./build/libs/labd/labd lab criar th-treino
./build/libs/labd/labd lab executar th-treino penguin -- whoami
./build/libs/labd/labd lab sessao th-treino penguin   # terminal interativo; saia com exit
./build/libs/labd/labd lab remover th-treino
```

## Abrir o jogo

No Linux, com [Godot 4.7](https://godotengine.org/download), Git, Podman rootless, CMake, compilador C++20 e Zig 0.17.1 (veja o [CONTRIBUTING](CONTRIBUTING.md)), rode a partir da raiz do checkout:

```bash
bash tools/instalador/jogar-dev.sh --atualizar
```

O script atualiza a `main` por fast-forward, compila o `labd` incrementalmente, prepara a imagem se a receita ou a imagem local mudou, confere o ambiente e importa os recursos da Godot quando necessário. Omita `--atualizar` para jogar na branch atual ou adicione `--preparar` para apenas preparar. Se o executável da Godot tiver outro nome, use `TH_GODOT=/caminho/da/godot`. No editor, abra `apps/godot/project.godot`. A Godot procura o `labd` em `build/libs/labd/labd` por padrão e aceita `TH_LABD` para usar outro caminho.

Na tela inicial, Enter entra na estação. Use WASD ou setas para andar e E ou espaço para interagir. O CRT bege abre um terminal ligado ao laboratório Linux. F11 alterna entre acoplado e tela cheia, F10 volta à estação mantendo a sessão e Esc ou F12 pausam.

No Windows, o labd roda dentro do WSL 2 ([ADR 0011](docs/adr/0011-labd-no-wsl.md)). Para desenvolver com o labd compilado do repositório, com uma distribuição Ubuntu ou Debian instalada, prepare uma vez com `tools\windows\preparar.cmd` (instala o Podman e o compilador no WSL, compila o labd e constrói a imagem) e abra o jogo normalmente.

## Documentos

- [Guia do projeto](docs/guia/index.html) e [painel de arquitetura](docs/painel/arquitetura.html)
- [Roadmap](docs/roadmap.md)
- [ADRs](docs/adr/README.md)
- [Modelo de ameaças](docs/seguranca.md)
- [Direção de arte](docs/direcao-de-arte.md), [auditoria dos sprites](docs/assets/auditoria-sprites.md) e [tiles, objetos e gerador de mapas](docs/assets/tiles.md)
- [Protocolo frontend ↔ labd](docs/arquitetura/protocolo.md) (rascunho)
- [Project Genesis](docs/design/project-genesis.md), o documento de visão original

Terminal Heroes faz parte de uma franquia de jogos educacionais ao lado de [Ovelhas Elétricas Sonham com SQL?](https://github.com/Lorenzo-Donato/ovelhas-eletricas-sql).

## Licença

Código sob a [Licença MIT](LICENSE). Assets de terceiros mantêm suas próprias licenças, registradas em [THIRD_PARTY_ASSETS.md](THIRD_PARTY_ASSETS.md).
