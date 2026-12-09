# 0002. Godot 4.7 no frontend e um processo C++20 separado (labd) para o laboratório

- **Status:** aceito
- **Data:** 2026-12-09

## Contexto

O documento de visão pedia protótipos em Raylib e em Godot antes de escolher. A [análise de viabilidade](https://claude.ai/artifact/JhuhfP9vifaki5MR4a2oG4) mostrou que o que torna o jogo único (Linux real, terminal, validação por estado) não depende da engine, e que a maior parte das horas de um dev solo vai para mapas, NPCs, diálogos, UI e animação. Os cinco pinguins já existem com 8 direções e caminhada de 8 frames.

## Decisão

- **Frontend:** Godot 4.7 (GDScript para gameplay e apresentação). O frontend desenha o mundo e a grade do terminal e envia intenções. Ele nunca executa processos no host.
- **labd:** um executável C++20 sem dependência de engine. Ele cuida dos laboratórios, das sessões de terminal, das sondas e dos validadores.
- **Entre os dois:** um protocolo local por socket (Unix socket no Linux, named pipe no Windows), com mensagens JSON. O rascunho está em [protocolo.md](../arquitetura/protocolo.md).

O estado de cada terminal vive no labd, então esconder o painel no jogo nunca encerra a sessão.

## Alternativas consideradas

- **Raylib 6.2 + C++20:** terminal mais direto (o Ghostling já integra Raylib e libghostty-vt), mas mapas, colisão, UI e animação seriam escritos à mão. Estimativa de 30–50% a mais de tempo até a vertical slice.
- **Godot com tudo dentro (GDExtension com PTY e laboratório):** acopla o ciclo de vida das sessões ao da engine e prende o núcleo à ABI do godot-cpp.
- **Dois protótipos completos:** custam semanas sem informação nova relevante.

## Consequências

Trocar de engine depois exige reescrever só o frontend. O labd é testado sem abrir a Godot. Toda decisão sobre o que rodar, como qual usuário e em qual laboratório é tomada no labd a partir de configuração confiável, nunca a partir de campos enviados pelo frontend.
