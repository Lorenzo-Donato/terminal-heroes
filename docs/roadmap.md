# Roadmap

Este é o plano de execução. Ele consolida os quatro roadmaps do material inicial (as Fases 0–4 do Raylib, o checklist "Núcleo Linux", as Fases 0–8 e Entregas P0–P3 do [Project Genesis](design/project-genesis.md), e a lista 001–010). M0 a M5 formam a vertical slice **The Permission Gate**. O M3 pode andar em paralelo com M1 e M2.

As estimativas assumem cerca de 20 horas por semana e são ordens de grandeza.

## M0 — Genesis (1 semana)

- [x] ADRs da engine, do terminal, do laboratório, do isolamento e da validação
- [x] Modelo de ameaças inicial
- [x] Auditoria dos sprites existentes e direção de arte a partir das pranchas
- [x] Esqueleto: projeto Godot 4.7 e labd C++20 com testes e CI
- [x] Revisão e merge deste marco

## M1 — The First Process (1–2 semanas)

- [x] labd cria, reseta e destrói um contêiner Debian slim rootless com limites e sem rede
- [x] Imagem do laboratório versionada em `environments/`
- [x] Executar comandos como usuários específicos, com argumentos estruturados
- [x] Testes de integração com Linux real: isolamento do host, limites, limpeza de órfãos
- [x] Arquitetura em portas e adaptadores com fitness functions no CI ([ADR 0007](adr/0007-arquitetura-hexagonal-e-fitness.md))
- [x] Painel de arquitetura em HTML e guia de referência do projeto
- [x] Revisão e merge deste marco

## M2 — The Living Terminal (2–4 semanas)

- [x] Laboratório em Debian 13 (trixie) com páginas de manual, htop e tree
- [x] PTY via `podman exec -it` dentro do labd, sessão persistente e `labd lab sessao` ([ADR 0008](adr/0008-sessoes-por-pty-no-labd.md))
- [x] libghostty-vt por sessão: grade de células, cores, UTF-8, caracteres largos, cursor e 10.000 linhas de histórico
- [x] Protocolo local frontend ↔ labd, por stdio ([ADR 0009](adr/0009-protocolo-por-stdio.md))
- [x] Grade de células desenhada na Godot: cores, cursor, UTF-8, caracteres largos
- [x] Teclas especiais, Ctrl+C/D/Z, resize, colar, rolar o histórico (roda e Shift+PageUp) e copiar com seleção (Ctrl+Shift+C)
- [x] Terminal pelo teclado ([ADR 0013](adr/0013-terminal-pelo-teclado.md)): busca (Ctrl+Shift+F), seleção pelo teclado (Ctrl+Shift+Espaço), cópia além da tela, referência de atalhos, modo purista e preferências salvas
- [x] Esconder e reabrir sem perder a sessão (interface na Godot feita no M4)
- [x] Testar bash, less, man, nano, vim e htop

## M3 — The First Penguin (1–2 semanas)

- [x] Importar os cinco pinguins com âncora nos pés ([auditoria](assets/auditoria-sprites.md), `tools/sprites/importar.py`)
- [x] Movimento em 8 direções normalizado, câmera e colisão
- [x] Uma sala da estação polar com porta, CRT e NPC
- [x] Tilesets e objetos do PixelLab importados, com o tipo de cada terreno (chão, parede, água) e colisão ([tiles](assets/tiles.md))
- [x] Gerador de mapas por semente: ilha, prédio com salas, portas e objetos, sempre com caminho até o CRT

## M4 — Context Is Everything (1–2 semanas)

- [x] Input router: Exploration, Dialogue, TerminalDocked, TerminalFullscreen, Pause (`RoteadorEntrada`)
- [x] Interagir com o CRT abre a sessão da missão; o contexto (laboratório, usuário, host, título e objetivos) é resolvido no labd
- [x] Painel de objetivo, modo docked e fullscreen; sair do terminal só o esconde e a sessão continua

## M5 — The Permission Gate (2–3 semanas)

- [x] Manifesto declarativo da missão ([content/missions](../content/missions/README.md))
- [x] Validador por acesso efetivo; `chmod 777` e privilégio excessivo rejeitados
- [x] Porta abre, luz vermelha vira verde, NPC reage, progresso salvo, reset funciona
- [ ] Testes adversariais e um playtest com alguém que nunca usou terminal

## Depois da vertical slice (Alpha)

- [ ] M6 — Penguin Virtual Machine: QEMU headless, overlay qcow2, QMP isolado, sessão por SSH; depois WHPX no Windows
- [ ] M7 — Missões Who Am I, The Forgotten Manual, A Home for Everything, Before the Storm e The Silent Radio (feitas, na campanha da vertical slice) e o primeiro chefe
- [ ] Uma rodada de pesquisa de assets, só para as salas do Alpha

O plano em ciclos (segurança, cérebro dos terminais, estação viva, distribuição) está em [plano-mestre.md](plano-mestre.md).

Prioridades e ideias de jogabilidade depois do primeiro teste completo: [backlog-gameplay.md](backlog-gameplay.md).

Prioridade atual: [The Thinking Station](thinking-station.md). A recuperação do Linux e a continuidade pedagógica vêm antes das expansões. O histórico do isolamento e o descarte de campanhas estão em [The Station Never Sleeps](station-never-sleeps.md).

O [Teatro de Bootstead](teatro.md) integra as cenas, os vínculos e a carta de Nix à campanha. A [bíblia narrativa](design/biblia-narrativa.md) e o [plano narrativo por etapas](design/plano-narrativo.md) detalham a abertura proposta em Bootstead e sua ligação com The First Boot e a campanha existente.

Fora do horizonte atual: regiões além de Phosphor Village e da estação polar, multi-host completo, editor de desafios, revisão espaçada, Android e o crossover com outros jogos da franquia.
