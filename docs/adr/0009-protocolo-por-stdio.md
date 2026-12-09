# 0009. Protocolo local pelo stdio do labd, com nlohmann/json

- **Status:** aceito
- **Data:** 2026-12-09

## Contexto

O rascunho do protocolo previa um Unix socket em `$XDG_RUNTIME_DIR`. Ao implementar, verificamos que a Godot 4.7 não tem cliente de Unix socket (`StreamPeerUnix` não existe), mas tem `OS.execute_with_pipe`, que inicia um processo e devolve o stdin/stdout dele. Do lado C++, o labd precisa ler e escrever JSON com segurança.

## Decisão

- A Godot inicia `labd servir` como filho e o protocolo corre em JSON Lines pelo stdin/stdout.
- O labd usa a [nlohmann/json](https://github.com/nlohmann/json) 3.12.0 (MIT, só cabeçalhos), baixada pelo CMake (FetchContent) numa tag fixada e usada só dentro de `protocolo/`.

## Alternativas consideradas

- **Unix socket ou TCP em 127.0.0.1:** pedem permissão de arquivo ou token para impedir que outro processo local se conecte. Com a Godot, também pediriam um GDExtension (socket Unix) ou exporiam uma porta (TCP).
- **GDExtension carregando o labd como biblioteca:** contraria o [ADR 0002](0002-godot-mais-labd.md). Um travamento no labd derrubaria o jogo.
- **Parser JSON próprio:** é superfície de ataque sem ganho, já que a entrada vem de outro processo.

## Consequências

- Nenhum processo além da Godot fala com o labd, e o ciclo de vida fica amarrado: a Godot fecha, o stdin fecha e o labd termina.
- Rodar o labd separado da Godot (para depurar) continua possível: `labd servir` aceita JSON digitado no terminal.
- No Windows (M6) o mesmo desenho funciona, já que `execute_with_pipe` existe lá. O named pipe do rascunho sai do plano.
