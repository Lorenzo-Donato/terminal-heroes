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

## Campanha disponível

- Bootstead e o prólogo opcional The First Boot, com dicas progressivas e manual.
- Seis missões principais, de Who Am I? a The Permission Gate.
- Atlas da Estação Linux, Revisão em Dupla e Rota dos Sinais.
- Taberna das Duas Canecas, calendário, Vigília da Mina (aquecedor ligado ao processo no Linux) e Ronda dos Logs (Terminal de Turnos com filtragem de logs, pipes, `uniq` e script Bash executável).

## Próximas etapas

1. **Polimento pedagógico (manual).** O incremento automatizado (orientação por etapa, pistas, diagnósticos e Handbook para todas as missões validáveis) está implementado e testado; falta o playtest completo com iniciantes reais ([playtest-first-flight.md](playtest-first-flight.md)).
2. **Mundo reativo.** Implementado na Vigília da Mina (conforto visual, chaleira de Bruma, manômetro interativo, cena única de queda, entradas físicas e descobertas no diário) e no rádio; próximos passos ampliam consequências para novos equipamentos e serviços.
3. **Sistema de mobiliário.** Unificado em `CatalogoMobiliario`, `Objeto.criar_movel` e `InteriorPolar` (catálogo declarativo de peças, escalas, âncoras nos pés, colisões na base, ordenação por Y, interiores da Taberna/Mina e placas físicas de entrada na base).
4. **Refatoração estrutural.** Concluída a rodada inicial: `GestorBancadas` reduziu `Estacao` de 30 para 25 dependências de saída (`LIMITES_CE["Estacao"] = 26`); `CatalogoIdiomas` (`Ce = 0`) reduziu `Configuracoes` de 22 para 3 consumidores diretos e os pares recíprocos diretos de 9 para 5; e `RenderTerminal` separou métricas e desenho da grade de `TerminalVivo` (`terminal.gd` de 783 para ~610 linhas).
5. **Expansão do currículo.** Avançada com **A Ronda dos Logs (`log-watch`)** na Taberna (logs, pipes, `awk`/`cut`, `sort -u`/`uniq`, `chmod +x` e scripts Bash com `$1`) e **O Pulso do Gerador (`service-pulse`)** na Sala do Servidor (`>>`, `2>`, serviço em segundo plano, recarga ao vivo via `SIGHUP`, parada via `SIGTERM` e monitoramento contínuo); próximos passos ampliam administração de usuários/grupos, agendamento e redes.

A Rota dos Sinais usa TCP por loopback em um único laboratório. A infraestrutura multi-host e a virtualização com QEMU continuam no horizonte. Os checkpoints restauram arquivos. Na Vigília da Mina, o processo precisa ser iniciado novamente depois de restaurar.

O [plano mestre](plano-mestre.md) detalha os ciclos de engenharia. O [backlog de jogabilidade](backlog-gameplay.md) reúne ideias para playtests futuros. [The Thinking Station](thinking-station.md) cobre a continuidade pedagógica. [The Station Never Sleeps](station-never-sleeps.md) acompanha o isolamento e o descarte de campanhas.

O [Teatro de Bootstead](teatro.md) integra as cenas, os vínculos e a carta de Nix à campanha. A [bíblia narrativa](design/biblia-narrativa.md) e o [plano narrativo por etapas](design/plano-narrativo.md) detalham a relação entre Bootstead, The First Boot e a campanha.

Fora do horizonte atual estão o editor de desafios, a revisão espaçada, Android e o crossover com outros jogos da franquia.
