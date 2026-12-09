# 0003. Emular o terminal com libghostty-vt

- **Status:** aceito
- **Data:** 2026-12-09

## Contexto

O material inicial citava três emuladores (libvterm, libghostty-vt via Ghostling e libtsm via GodotXterm). Escrever um parser ANSI/VT próprio não se justifica.

| Opção | Estado em dez/2026 | Licença |
| --- | --- | --- |
| libghostty-vt | 1.0, ABI C estável desde nov/2026, usada em IDEs da JetBrains | MIT |
| libvterm | 0.3.3, parada desde 2024, sem reflow nem protocolo de teclado Kitty | MIT |
| GodotXterm | 4.0.3 para Godot 4.3+, baseada em libtsm | MIT |

## Decisão

O labd mantém uma instância de libghostty-vt por sessão: recebe os bytes do PTY, atualiza o estado e envia ao frontend snapshots ou diferenças da grade de células. As teclas chegam do frontend como eventos e são codificadas no labd.

## Alternativas consideradas

- **libvterm:** madura, mas parada e mais limitada. Fica como plano B se o build com Zig 0.17 se mostrar inviável em alguma plataforma.
- **GodotXterm:** útil para um protótipo de uma tarde, mas coloca o PTY dentro da Godot, contra o [ADR 0002](0002-godot-mais-labd.md).

## Consequências

O build do labd passa a exigir Zig 0.17 para compilar a libghostty-vt (ou um pacote pronto). A integração entrou no M2 atrás da opção `TH_GHOSTTY` do CMake, com a Ghostty fixada num commit e o Zig 0.17.1 vindo do PyPI no CI. A porta `EmuladorTerminal` mantém a libvterm viável como plano B sem mudar o resto do labd. Renderização, fontes, janela e PTY ficam do nosso lado, como a própria biblioteca determina.
