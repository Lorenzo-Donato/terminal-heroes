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
nucleo        tipos de vocabulário e validação de identificadores (só biblioteca padrão)
  └── laboratorio   montagem de comandos dos backends, ciclo de vida dos laboratórios
labd          executável: diagnóstico hoje; protocolo e sessões a partir do M2
```

Como no Ovelhas Elétricas, as dependências seguem um só sentido. `nucleo` não inclui nada além da biblioteca padrão, e só o executável junta as camadas. Novas camadas previstas: `terminal` (M2, sessões e libghostty-vt), `campanha` (M5, manifestos e validadores) e `protocolo` (M2).

## Frontend

`apps/godot` contém o projeto Godot. Ele não executa processos nem decide nada sobre o laboratório: só desenha, lê input e conversa com o labd pelo [protocolo](protocolo.md).
