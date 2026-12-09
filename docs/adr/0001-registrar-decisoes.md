# 0001. Registrar decisões de arquitetura em ADRs

- **Status:** aceito
- **Data:** 2026-12-09

## Contexto

Terminal Heroes junta quatro pilares (laboratório Linux, terminal, mundo e campanha) que mudam por motivos diferentes. O Ovelhas Elétricas mostrou que registrar cada decisão com contexto e alternativas evita rediscutir o que já foi pesado e deixa claro quando uma decisão foi substituída.

## Decisão

Cada decisão que muda a arquitetura, a fronteira de segurança ou uma dependência importante ganha um arquivo em `docs/adr/`, no formato de [0000-modelo.md](0000-modelo.md), com status `proposto`, `aceito`, `substituído por` ou `descontinuado`. O índice fica em [README.md](README.md).

## Alternativas consideradas

- **Só o documento de visão:** o [Project Genesis](../design/project-genesis.md) descreve o desejo, não o que foi decidido nem por quê.
- **Wiki externa:** fica fora do controle de versão e se separa do código.

## Consequências

Um PR que muda uma decisão traz o ADR junto. Revogar uma decisão é escrever um ADR novo e marcar o antigo como substituído.
