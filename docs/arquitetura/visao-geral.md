# Visão geral da arquitetura

Estado: **proposto**, com o esqueleto do M0 implementado.

```mermaid
flowchart LR
    subgraph Jogo["Frontend — Godot 4.7"]
        Mundo["Mundo, NPCs, UI"]
        Grade["Grade do terminal"]
        Input["Input router"]
    end
    subgraph Labd["labd — C++20"]
        Sessoes["Sessões + libghostty-vt"]
        Lab["Backends: Podman (M1), QEMU (M6)"]
        Validador["Sondas e validadores"]
    end
    Lab2[("Laboratório Linux\ncontêiner ou VM")]
    Input -- "teclas, intenções" --> Sessoes
    Sessoes -- "grade de células" --> Grade
    Validador -- "eventos de missão" --> Mundo
    Sessoes -- "PTY" --> Lab2
    Lab --> Lab2
    Validador -- "exec por identidade" --> Lab2
```

## Camadas do labd

```
nucleo        vocabulário e portas (ExecutorDeProcessos), validação de identificadores; só biblioteca padrão
  ├── processo     adaptador POSIX: fork/exec sem shell, grupo de processos, prazo e limite de saída
  └── laboratorio  interface Laboratorio e backend Podman (fala com o sistema só pela porta)
app           executável labd: linha de comando, diagnóstico e montagem das peças
```

O desenho segue portas e adaptadores ([ADR 0007](../adr/0007-arquitetura-hexagonal-e-fitness.md)). `processo` e `laboratorio` não se conhecem; o backend recebe o executor por injeção. O teste `arquitetura` do CTest confere as camadas, a ausência de ciclos e os limites de complexidade, e o [painel](../painel/arquitetura.html) mostra as métricas. Módulos previstos: `terminal` (M2, sessões e libghostty-vt), `protocolo` (M2) e `campanha` (M5, manifestos e validadores).

## Ciclo de vida de um laboratório (M1)

```mermaid
sequenceDiagram
    participant App as labd (app)
    participant Lab as LaboratorioPodman
    participant Exec as ExecutorPosix
    participant P as Podman
    App->>Lab: criar()
    Lab->>Exec: podman container exists th-gate
    Exec->>P: fork/exec (sem shell)
    P-->>Lab: 1 (não existe)
    Lab->>Exec: podman run --network=none --cap-drop=ALL ...
    App->>Lab: executar(penguin, [id, -un])
    Lab->>Exec: podman exec --user=penguin th-gate id -un
    Exec-->>App: ResultadoProcesso{0, "penguin"}
    App->>Lab: reiniciar() = remover() + criar()
```

## Frontend

`apps/godot` contém o projeto Godot. Ele não executa processos nem decide nada sobre o laboratório: só desenha, lê input e conversa com o labd pelo [protocolo](protocolo.md).

| Pasta | O que tem |
| --- | --- |
| `scripts/terminal` | Cliente do labd, protocolo e o terminal desenhado |
| `scripts/mundo` | Estação: `GeradorMapa` (mapa por semente), `Mapa` (grade, salas, objetos, alcance), `GerenciadorTiles` (TileSet com colisão por tipo de terreno), `Objeto`, `Pinguim` e `Estacao` |
| `assets/` | Pinguins, tiles e objetos importados por `tools/sprites` e `tools/tiles` ([tiles](../assets/tiles.md)) |
| `testes/` | Testes de unidade, da estação com física e ponta a ponta |
