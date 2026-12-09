# Terminal Heroes

[![testes](https://github.com/Lorenzo-Donato/terminal-heroes/actions/workflows/testes.yml/badge.svg)](https://github.com/Lorenzo-Donato/terminal-heroes/actions/workflows/testes.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

> *Every command is an adventure.*

Um RPG educacional de exploração em que pequenos pinguins aprendem Linux, Bash e administração de sistemas usando um Linux de verdade. Uma porta abre porque as permissões certas foram aplicadas, não porque o jogador digitou o comando esperado.

`penguin@antarctica:~$ whoami`

![Prancha de conceito](docs/referencias/prancha-conceito-2.png)

## Estado

O projeto está no **M1 — The First Process**: o labd já cria, executa, reseta e destrói laboratórios Linux reais em contêineres Podman rootless. Ainda não há jogo jogável. O plano completo está no [roadmap](docs/roadmap.md).

| Parte | Estado |
| --- | --- |
| ADRs, modelo de ameaças, direção de arte, auditoria dos sprites | Implementado |
| labd: laboratório Podman rootless sem rede, com limites, reset e limpeza de órfãos | Implementado e testado contra Podman real |
| labd: execução de comandos como usuários específicos, com prazo e limite de saída | Implementado e testado |
| Imagem do laboratório (`environments/lab-debian`) | Implementado; construída no CI |
| Arquitetura em portas e adaptadores com 11 fitness functions no CI | Implementado e testado |
| Projeto Godot 4.7 com configuração de pixel art e tela inicial | Implementado, abre em modo headless |
| Sessões de terminal, mundo, missões | Planejado (M2 a M5) |
| Máquinas virtuais QEMU, Windows | Planejado (M6) |

Referência rápida: o [guia do projeto](docs/guia/index.html) (regras, comandos, receitas, roadmap) e o [painel de arquitetura](docs/painel/arquitetura.html) (acoplamento, complexidade ciclomática, testes). São HTML: abra no navegador a partir do clone.

## Arquitetura em uma frase

A Godot desenha o mundo e o terminal; um processo C++20 separado, o **labd**, cuida dos laboratórios Linux, das sessões e da validação. O shell do jogador nunca roda no computador do jogador, só dentro do laboratório. Detalhes em [visão geral](docs/arquitetura/visao-geral.md) e nos [ADRs](docs/adr/README.md).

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
./build/libs/labd/labd lab criar treino
./build/libs/labd/labd lab executar treino penguin -- whoami
./build/libs/labd/labd lab remover treino
```

## Abrir o jogo

Instale a [Godot 4.7](https://godotengine.org/download) e abra `apps/godot/project.godot`.

## Documentos

- [Guia do projeto](docs/guia/index.html) e [painel de arquitetura](docs/painel/arquitetura.html)
- [Roadmap](docs/roadmap.md)
- [ADRs](docs/adr/README.md)
- [Modelo de ameaças](docs/seguranca.md)
- [Direção de arte](docs/direcao-de-arte.md) e [auditoria dos sprites](docs/assets/auditoria-sprites.md)
- [Protocolo frontend ↔ labd](docs/arquitetura/protocolo.md) (rascunho)
- [Project Genesis](docs/design/project-genesis.md), o documento de visão original

Terminal Heroes faz parte de uma franquia de jogos educacionais ao lado de [Ovelhas Elétricas Sonham com SQL?](https://github.com/Lorenzo-Donato/ovelhas-eletricas-sql).

## Licença

Código sob a [Licença MIT](LICENSE). Assets de terceiros mantêm suas próprias licenças, registradas em [THIRD_PARTY_ASSETS.md](THIRD_PARTY_ASSETS.md).
