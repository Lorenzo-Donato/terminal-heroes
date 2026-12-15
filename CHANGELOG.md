# Changelog

## [Não lançado]

### Desempenho

- **Terminal abre bem mais rápido no Windows:** o labd tira do PATH as pastas dos discos do Windows (`/mnt/c/...`) que o WSL acrescenta. Cada `podman` procura vários runtimes OCI ausentes em todas as pastas do PATH, e no WSL cada busca em `/mnt/<disco>` atravessa o 9p: uma chamada custava ~0,83 s e passa a ~0,05 s. Medido no PC de desenvolvimento com Before the Storm: abrir missão nova de 22 s para 6,2 s, reabrir de 6,9 s para 1,0 s, conferir objetivos de 9,5 s para 2 s.

### The Station Comes Alive

- **Vigília da Mina (validação real de processo + mundo reativo):** o manifesto agora suporta verificações `"ao_vivo": true` exigidas no laboratório ativo e ignoradas na conferência de checkpoint (que restaura apenas arquivos). Fabricar `~/shell.txt` e `~/vigia.txt` sem um `sleep 600` ativo não conclui mais a missão; estratégias alternativas equivalentes (como `basename "$SHELL"` e `pgrep`) continuam aceitas. A mina distingue visualmente estado desconhecido, frio e aquecido, exibe a chaleira de Bruma quando ela chega à mina quente, toca a reação única `mina.queda` na queda e diferencia conquista histórica de processo parado em falas, HUD e no manômetro interativo.
- **Otimização de validações em lote e grade incremental:** `validador.cpp` agrupa verificações `root` não desviadas por link em um único `podman exec` separado da conta do jogador, reduzindo execuções por validação em `who-am-i` e `silent-radio` (ambas com `validacao_em_lote: true`), preservando isolamento e proteção contra symlinks. O protocolo `labd` ↔ Godot agora envia atualizações incrementais da grade (`alteradas: [{"i", "t"}]`) quando menos da metade das linhas muda com as mesmas dimensões, caindo automaticamente para a grade completa na abertura, em `mostrar`, no redimensionamento e em grandes redesenhos (medição em `perfil_terminal.gd`: 1.988 bytes → 109 bytes por linha alterada em 80×24).
- **Refatoração estrutural (`GestorBancadas`, `CatalogoIdiomas` e `RenderTerminal`):** o ciclo de vida das bancadas (criação, limite de 4 PTYs, troca, validação, checkpoints e reset) saiu de `Estacao` para `GestorBancadas` (`Estacao Ce` 30 → 25; `LIMITES_CE["Estacao"] = 26`). A leitura de idioma/traduções migrou para `CatalogoIdiomas` (`Ce = 0`), reduzindo `Configuracoes` de Ca=22 para Ca=3 e os pares recíprocos diretos de 9 para 5. A apresentação e as métricas de grade/fonte de `TerminalVivo` saíram para `RenderTerminal` (`terminal.gd` reduzido de 783 para ~610 linhas, mantendo o limite de 800 linhas com folga).
- **Mobiliário declarativo, entradas físicas e descobertas:** `CatalogoMobiliario` unifica declarativamente peças, texturas, escalas, âncoras nos pés, colisões na base, layouts de interiores (`InteriorPolar` com `y_sort_enabled`) e placas físicas de entrada da base Antarctica (Taberna/Mina, Estação Linux e Doca da Rota dos Sinais, mantendo `T`, `L` e `G`), além do manômetro da mina, do quadro de turnos da taberna e do cofre do arquivo com registros no diário.
- **Segurança e modelo de ameaças:** [docs/seguranca.md](docs/seguranca.md) atualizado com isolamento por campanha, trava de concorrência, checkpoints de 32 MiB, verificações `"ao_vivo": true`, lote seguro de `root` com proteção contra symlinks, amostras independentes em missões de script, diagnóstico sem shell e grade incremental.
- **Expansão do currículo — O Pulso do Gerador (`service-pulse`):** nova missão Linux real no Terminal do Gerador (`pc-gerador`, na Sala do Servidor) cobrindo redirecionamento de acréscimo (`>>`), redirecionamento de stderr (`2>`), serviço em segundo plano (`/srv/gerador/pulso.sh &`), recarga ao vivo via `SIGHUP` (`kill -HUP`) e parada limpa via `SIGTERM` (`kill -TERM`), com verificação `"ao_vivo": true` do PID em execução, monitoramento periódico a cada 4s, indicador reativo na base, diagnósticos PT/EN e três novas fichas no Handbook (`anexar`, `stderr`, `sinais`).
- **Expansão do currículo — A Ronda dos Logs (`log-watch`):** nova missão Linux real no Terminal de Turnos da Taberna (`pc-taberna`) cobrindo filtragem de logs (`grep`), pipes (`|`), extração de colunas (`awk`/`cut`), valores únicos ordenados (`sort -u`/`uniq`), permissão de execução (`chmod +x`) e scripts Bash com parâmetro (`#!/bin/bash`, `"$1"`). O validador confere os resultados em `/srv/turnos/estacao.log` e testa o script contra a amostra independente `/srv/turnos/amostra.log` (impedindo respostas fixas), com proteção contra symlinks, diagnósticos por etapa em PT/EN, três novas fichas no Handbook (`unicos`, `script-bash`, `execucao`) e indicador reativo no quadro de turnos da taberna.
- **Diagnóstico de primeira execução (`DiagnosticoAmbiente`):** tela dedicada em **Configurações → Diagnóstico do ambiente** (navegável por teclado, em PT/EN) que executa `labd --diagnostico` sem shell (direto no Linux ou via `wsl.exe` na distro configurada no Windows), verifica disponibilidade de `labd` e Podman e orienta o próximo passo em caso de falha.
- **Pedagogia e Handbook (PT/EN):** orientação passo a passo e pistas por etapa estendidas para `night-watch`, `linux-station`, `signal-route` e `two-penguin-review`; diagnósticos específicos de `~/shell.txt` e de arquivo fabricado sem processo ativo na Vigília; novas fichas no Handbook (`segundo-plano`, `arvore`, `duas-contas`).
- **Limitações conhecidas:** o playtest completo com iniciantes reais (`docs/playtest-first-flight.md`) e o teste físico de teclado ABNT2 permanecem manuais; a infraestrutura multi-host/QEMU fica para ciclos seguintes.

### Atualização do jogo

- `th` atualiza e abre o jogo instalado no Linux. O canal opcional `dev-main` distribui os pacotes Linux e Windows que passaram no CI da `main`.
- `Instalar-Terminal-Heroes-Dev.cmd` instala, atualiza e abre a pré-release no Windows. O atalho de atualização mantém o canal e o instalador reutiliza a distribuição WSL.
- `tools/instalador/jogar-dev.sh` automatiza a preparação do checkout e reaproveita a compilação, a importação de recursos e a imagem do laboratório.

### No Penguin Left Behind

- Todas as bancadas apresentam a atividade no painel da estação, com introdução, objetivos, conceitos, dicas compartilhadas com o NPC e explicação de cada objetivo cumprido. A próxima missão pode ser aberta a partir do próprio terminal.
- Primeiros Passos é uma prática opcional em Who Am I?. The Forgotten Manual ensina a navegar em `man` e `less` e propõe um rascunho em vi/Vim.
- A roda navega no programa quando a tela é alternativa e percorre o histórico na tela principal. As teclas de navegação chegam ao programa real.
- O labd guarda o trabalho parcial e edições posteriores à conquista. Pedidos de reset são registrados no save e no labd para retomar operações interrompidas. O painel de Revisão em Dupla suporta o intervalo entre o fechamento dos PTYs e a confirmação do reset.

### The Thinking Station

- Catálogos carregados por idioma centralizam os textos do jogo e usam português como fallback. Revisão em Dupla agora mostra Aurora caminhando até a bancada, executando um diagnóstico de amostra no Linux e orientando a próxima etapa após a validação.
- O labd publica um checkpoint validado antes de confirmar a conclusão de uma missão. Se a captura ou gravação falhar, os objetivos verificados aparecem e a conquista continua pendente.
- O comando `labd campanha salvar ID MISSAO` guarda os arquivos de trabalho para recuperar o laboratório após uma parada. A captura manual tem limite de 32 MiB e preserva permissões, donos e ACLs.

- A conclusão aparece imediatamente. Se gravar o save falhar, a estação informa o problema e conserva o progresso anterior.

### The Station Never Sleeps — isolamento inicial

- Saves recebem identidade de campanha e abrem laboratórios Linux distintos; novo jogo, reset e sobrescrita não reutilizam o laboratório de outro slot.
- Trava por campanha evita duas instâncias concorrentes. A limpeza genérica preserva campanhas e o save JSON usa substituição atômica.
- Laboratórios parados não são mais recriados silenciosamente para campanhas identificadas. Restauração durável após reinício e descarte dos recursos de campanhas apagadas ainda estão pendentes.
- Regressão real de isolamento no CI e [plano de continuidade](docs/station-never-sleeps.md).
- Apagar ou substituir um slot agenda o descarte do laboratório por identidade. O jogo repete a tentativa em segundo plano quando a campanha está em uso e preserva as campanhas ainda referenciadas nos slots locais.

### A Living Station

- The Silent Radio mostra falha, sinal fraco, recuperação e operação a partir do Linux, com indicadores, áudio, diálogo e uma vinheta. A observação continua sem PTY e a conquista fica registrada mesmo após uma recaída.
- O rádio tem briefing, dicas progressivas e explicação pós-missão em português e inglês.
- A grade redesenha só as linhas que mudam. A configuração de atalhos pode reservar as teclas F para o shell ou para a estação.
- Os menus, saves, falas e instruções das missões têm tradução inglesa. O manifesto e as verificações de Linux continuam como fonte dos objetivos.
- Um perfil integrado informa latência, saída longa e quadros; a captura da estação verifica o posicionamento da vinheta.
- [Guia da estação, medições e pendências](docs/a-living-station.md).


## [0.3.0] - 2026-12-10

- Licença MIT.
- Os textos das missões (bem-vindo.txt, LEIA-ME.txt e o recado do terminal) quebram entre palavras em até 44 colunas e cabem no terminal acoplado; antes, o `cat` cortava palavras no meio ("pass / os"). Uma checagem de fitness barra linhas mais largas nesses textos. Os registros `.log` continuam como estavam, porque grep confere linha a linha.

### Instaladores

- O repositório ficou público: os instaladores e o aviso de versão nova baixam do GitHub sem login. Com o repositório privado, todo download dava 404 e nada chegava ao Windows.
- Windows: o instalador escolhe uma distribuição do WSL que sirva (a padrão, ou a primeira que não seja do Docker Desktop, Rancher ou Podman Desktop) e grava o nome para o jogo usar a mesma. Antes, com o Docker Desktop como padrão, o instalador parava dizendo que o usuário era root e o jogo procurava o labd no lugar errado.
- `integracao_seguranca` mostra o estado do contêiner (parado, OOM, código de saída) quando o laboratório não volta depois de uma carga, para achar a causa da falha que aparece às vezes no CI depois do teste de memória.

### Operation: Keyboard First (terminal pelo teclado)

- Atalhos do terminal separados dos do shell ([ADR 0013](docs/adr/0013-terminal-pelo-teclado.md)): o emulador só fica com Ctrl+Shift, Shift com as teclas de rolagem e Ctrl+=/-/0. **Ctrl+V não cola mais** (vai ao programa, como em qualquer terminal); cole com Ctrl+Shift+V ou com o botão direito. Ctrl+C com seleção continua copiando, e dá para desligar em Configurações.
- Ctrl+_ (desfazer), Ctrl+Espaço (marca), Ctrl+\, Ctrl+] e Ctrl+@ chegam ao programa com os bytes do xterm.
- Histórico: Shift+↑/↓ rolam uma linha, além de Shift+PgUp/PgDn/Home/End. Na tela alternativa (Vim, Less) essas teclas vão ao programa. Saída nova não arrasta a vista para o fim, e um aviso "↓ nova saída abaixo" aparece embaixo, fora do texto.
- Busca no histórico (Ctrl+Shift+F) feita pela libghostty-vt: digitar já procura, Enter vai à ocorrência anterior, Shift+Enter à seguinte, com "3 de 12" e destaque.
- Seleção só pelo teclado (Ctrl+Shift+Espaço), como o copy mode do tmux: hjkl ou setas, 0 e $, g e G, PgUp e PgDn, v marca, y copia. Copiar além da tela (pelo teclado ou pelo mouse) pede o texto ao labd (pedido `trecho`).
- Colar usa o codificador da libghostty-vt: com o bracketed paste ligado, um texto de várias linhas não é executado linha a linha.
- Referência de atalhos (Ctrl+Shift+H) e modo purista (Ctrl+Shift+P): só o terminal, sem painel nem linha de dicas; F1 mostra o painel com a dica por alguns segundos.
- Configurações novas, salvas: estilo do cursor (bloco, barra, sublinhado), cursor piscando ou não, contraste alto, modo purista, Ctrl+C copiando e linhas de histórico (5.000, 10.000 ou 50.000; `labd servir --historico N`). A letra mudada com Ctrl+=/- dentro do jogo também fica salva.
- Desenho mais leve: um trecho ASCII sai num só `draw_string`, o cursor só pede redesenho quando pisca e o cliente separa as linhas do labd com `find()` em vez de olhar byte a byte em GDScript. Texto com antialiasing em tons de cinza, mais legível.
- Sem foco, o cursor vira um contorno em vez de sumir.
- Limitações conhecidas: a grade ainda vai inteira a cada mudança de tela; a busca diferencia acentos (só letras ASCII são comparadas sem maiúsculas); ao copiar além da tela, o corte da primeira e da última linha é por caractere, aproximado quando há caracteres largos antes dele; os atalhos não são configuráveis tecla a tecla.

### Antarctic Shield: segurança do laboratório (Ciclo A, primeira parte)

- Laboratório com teto de 1024 descritores abertos (limite rígido) e sem core dump.
- `integracao_seguranca`: testes de abuso com cargas finitas, só dentro do laboratório. Fork bomb para em 128 processos, um processo de 400 MiB morre num laboratório de 256 MiB e abrir 2000 arquivos para em 1024; o laboratório segue respondendo em todos. O teste também confere as capacidades (nenhuma para o penguin), o seccomp, que `mount` e o sysrq são recusados, que não há dispositivos nem processos do host, que inodes contam na memória do laboratório e que reiniciar recupera um laboratório cheio de processos.
- Ao abrir o jogo, o labd remove os laboratórios do jogo que não pertencem a nenhuma missão atual; os das missões ficam.
- Modelo de ameaças atualizado (privilégios, laboratórios esquecidos, validação e manifestos, distribuição).
- Validador: verificações como root não seguem links do jogador. Antes, `ln -s` para o gabarito completava o Before the Storm sem copiar nada; agora um caminho desviado por link reprova a verificação (`"segue_links": true` libera quando a missão precisa olhar o link). Um só `realpath` por validação.
- Protocolo testado com payloads hostis (JSON malformado, tipos trocados, UTF-8 inválido, 30 mil níveis de aninhamento, `../` na missão): cada um vira erro e o servidor segue atendendo.
- Escrever no terminal nunca bloqueia o labd: os bytes que o programa ainda não leu esperam numa fila de até 64 KiB por sessão. Antes, colar um texto grande enquanto um programa não lia o terminal (um `sleep`, um laço) travava o jogo inteiro até ele ler.
- `integracao_seguranca`: a fork bomb roda no bash com o xargs batendo no teto (o dash encerrava o shell no primeiro fork recusado e deixava os processos presos); o teste espera o laboratório voltar e mostra no log o que ele enxerga do cgroup.
- `Instalar-Terminal-Heroes.cmd` explica quando não consegue baixar o instalador (sem internet ou sem versão publicada).

### Instalador e executável (0.2.0)

- Release automático no GitHub a cada tag `v*` (`.github/workflows/release.yml`): jogo exportado para Windows e Linux, labd portátil (só depende da libc), imagem do laboratório e `SHA256SUMS` ([ADR 0012](docs/adr/0012-distribuicao-por-release.md)).
- Instalador que também atualiza: `Instalar-Terminal-Heroes.cmd`/`instalar.ps1` no Windows (instala o WSL se faltar) e `instalar.sh` no Linux. Confere o sha256 de tudo e só baixa o que mudou (jogo, labd ou imagem). Cria os atalhos "Terminal Heroes" e "Atualizar Terminal Heroes".
- O jogo exportado usa o labd instalado em `~/.local/share/terminal-heroes` e avisa no menu quando sai uma versão nova.
- Opção `TH_LABD_PORTATIL` no CMake: libghostty-vt estática e libstdc++/libgcc embutidas.

### Tela inicial e jogos salvos (0.2.0)

- Tela inicial com Continuar, Novo jogo, Carregar jogo, Configurações e Sair, pelo teclado ou pelo mouse.
- Três espaços de jogo salvo em `user://saves`, com missões concluídas e a data; começar um jogo novo num espaço ocupado pede confirmação. O progresso antigo vira o espaço 1.
- Configurações salvas: tela cheia, tamanho da letra do terminal e idioma (o inglês vem depois).
- Na pausa, M volta ao menu principal.
- Plano mestre "Operation: The Intelligent Penguin" em `docs/plano-mestre.md`.

### Eventos das missões e uma história contínua

- Eventos declarados por missão (`EventosMissao`): ao cumprir um objetivo ou concluir a missão, o mundo reage. Ações de estado (`abrir`, `clima`) são refeitas ao carregar e ao reiniciar; ações de momento (`aviso`, `fala`) acontecem na hora. A Permission Gate deixou de ser um caso especial na estação.
- Before the Storm termina com a nevasca começando (neve caindo e luz mais fria) e o rádio caindo; a The Silent Radio começa por causa da tempestade, e terminar ela traz o rádio de volta e o tempo limpo. O pinguim da estação comenta o que aconteceu na conversa seguinte.
- Validador: código 125 (podman), 126 e 127 (exec) ou morte por sinal não contam mais como "acesso negado" numa verificação que espera falha.

### Who Am I? redondinha

- O terminal da primeira missão abre com um recado: o que é um comando, que se aperta Enter, por onde começar (`cat bem-vindo.txt`) e que F1 dá dica. A mensagem de boas-vindas ensina `echo` e `>` com um exemplo.
- Objetivos em ordem de dificuldade: primeiro a palavra-código (só `cat` e `echo`), depois `whoami` e por fim `id`, reaproveitando o `>`. Aceita mais jeitos certos: maiúsculas e espaços em volta, e a saída inteira de `id` no `uid.txt`.
- F1 no terminal mostra a próxima dica no painel de objetivos, de qualquer missão, sem precisar sair do terminal e ir até o pinguim da estação. As dicas da Who Am I? foram reescritas para quem nunca viu um terminal.

### Testes e CI mais rápidos

- A libghostty-vt passa a ser compilada para CPU genérica (`-Dcpu=baseline`) e, no CI, a biblioteca pronta fica em cache pelo commit fixado da Ghostty: a compilação dela (4 a 7 min por execução) só se repete quando o commit ou o Zig mudam.
- `integracao_missao` vira uma entrada do CTest por missão (`integracao_missao_<nome>`), cada uma no seu contêiner, e o CI roda o `ctest` em paralelo. A fixture `imagem_lab` constrói a imagem do laboratório uma vez antes dos testes com Podman.
- A imagem do laboratório fica no cache do CI, renovada quando o Containerfile muda e uma vez por mês.
- Toda missão validável de `content/missions` precisa ter casos adversariais no teste de integração, senão o teste falha.

### Terminal sem travar e objetivos ao lado

- A validação dos objetivos roda em segundo plano no labd. Antes, cada Enter disparava vários `podman exec` na mesma thread do terminal, e ele congelava até todos terminarem (pior no WSL). Pedidos que chegam durante uma validação viram uma só conferência a mais, e reiniciar a missão descarta resultados antigos.
- O painel de objetivos não cobre mais o terminal: acoplado ou em tela cheia, ele fica numa coluna à direita e o terminal encolhe para dar lugar. Em tela cheia ele agora aparece também.

### Terminal mais amigável

- Ctrl+C copia quando há texto selecionado (sem seleção continua interrompendo o programa) e Ctrl+V cola, como no Windows Terminal; Ctrl+Shift+C e Ctrl+Shift+V seguem valendo. O botão direito copia a seleção ou, sem seleção, cola.
- Ctrl+= e Ctrl+- mudam o tamanho da letra (de 8 a 24) e Ctrl+0 volta ao normal; o tamanho vale para todos os terminais da partida.
- Teclado ABNT2: AltGr chega como Ctrl+Alt no Windows, e agora o caractere dele (AltGr+Q é "/", AltGr+E é "°") vai ao shell em vez de virar atalho.
- Margem entre a borda e o texto, e a barra de dicas do terminal mostra os atalhos novos.

### Feedback ao cumprir objetivos

- Cada objetivo cumprido aparece na hora num aviso com brilho de fósforo, e o fim da missão ganha uma comemoração maior. Os avisos entram numa fila (`Aviso`), um de cada vez.
- A primeira conferência depois de abrir ou reiniciar a missão só mostra o estado, sem avisar o que já vinha cumprido.

### Before the Storm

- Nova missão entre A Home for Everything e The Silent Radio, para fechar a lacuna de `cd`, `pwd` e `cp` na progressão básica: vem tempestade e o jogador copia a pasta `mapas` inteira (com subpastas) e o diário mais recente para o disco de backup em `/srv/backup`, e grava o caminho absoluto da pasta do farol.
- Armadilhas: mover em vez de copiar, `cp` sem `-r` (as subpastas ficam de fora), o diário mais antigo e caminho relativo não passam. Copiar a pasta duas vezes não atrapalha.
- Testes adversariais contra Podman real com três soluções diferentes e cinco jeitos errados; a estação passa pelas seis missões.

### The Silent Radio

- Quinta missão da campanha, antes da Permission Gate: o rádio da base ficou mudo e o registro dele tem 60 linhas. O jogador separa as linhas de erro com grep e `>`, conta com `grep -c` ou `wc -l`, descobre com `|` qual antena falhou mais e corrige a frequência no `radio.conf` sem mexer no resto (sed ou editor).
- Armadilhas: uma linha "nenhum erro" em minúsculas pega quem usa `grep -i`; reescrever o arquivo inteiro com `echo` não passa.
- Testes adversariais contra Podman real com três soluções diferentes e quatro jeitos errados; a estação passa pelas cinco missões.

### Campanha da vertical slice

- Quatro missões em ordem, cada uma num laboratório próprio e validada pelo labd: Who Am I? (cat, whoami, id, redirecionamento), The Forgotten Manual (man, --help, ls -a, wc, sort), A Home for Everything (mkdir, mv, rm, curingas) e The Permission Gate, que destrava a porta do servidor.
- O CRT abre a primeira missão não concluída; ao concluir, o jogo salva, mostra "Missão concluída", o pinguim da estação parabeniza e o CRT passa à próxima.
- Dicas progressivas no manifesto (`dicas`, da mais vaga à mais direta), mandadas em `sessao_aberta`; com o terminal da missão aberto, cada conversa com o pinguim da estação dá a próxima.
- R na pausa reinicia a missão do terminal; só a Permission Gate fecha a porta de novo.
- Testes: campanha e progresso na unidade; estação passando pelas quatro missões, dicas, porta e reinício; testes adversariais de cada missão nova contra Podman real (soluções diferentes passam, o jeito errado não).

### M5 — The Permission Gate (jogo)

- O CRT abre a Permission Gate. Depois de cada comando (Enter) o jogo pede ao labd que confira os objetivos, e o painel marca com ✓ os cumpridos.
- Missão completa: o portão do servidor abre (com a animação do PixelLab, ou recolhendo quando visto de lado), a luz do painel fica verde, o pinguim da estação comemora e o progresso fica salvo em `user://progresso.json`. Ao voltar ao jogo, a porta continua aberta.
- Na pausa, R reinicia a missão: o labd volta o laboratório ao estado inicial, e portão, luz e progresso voltam ao começo.
- Testes: progresso salvo e lido (e arquivo corrompido), pedidos validar e reiniciar, R na pausa; estação com objetivos marcados, portão abrindo e deixando passar, luz verde, fala do NPC e reinício; ponta a ponta resolvendo a Permission Gate contra Podman real (777 recusado, grupo + 640 aceito, reinício).

### M5 — The Permission Gate (labd)

- Manifesto declarativo das missões em `content/missions/*.json`, embutido no labd na compilação: laboratório, usuário, host, título, preparação do estado inicial e objetivos com verificações. `treino` e `permission-gate` são as primeiras.
- Módulo `missao` no labd: lê e valida o manifesto, prepara o laboratório e confere cada objetivo pelo acesso efetivo, com um processo por identidade (`podman exec --user`) fora da sessão do jogador ([ADR 0006](docs/adr/0006-validacao-por-estado-de-fora.md)).
- Protocolo: `validar` → `validacao` (um booleano por objetivo e `completa`), `reiniciar` → `missao_reiniciada`, e `validavel` em `sessao_aberta`.
- Imagem `lab-debian:0.3`: grupo `oficina`, usuários `porta` (controlador da porta, sem login) e `visitante`, e `penguin` no grupo `oficina`.
- O `podman exec` repassa o stdin quando há entrada (antes ela se perdia).
- Testes: unidade do manifesto e do validador; protocolo com validar e reiniciar; integração contra Podman real com chmod 777, 644 e 660 recusados, soluções por grupo e por ACL aceitas, conteúdo alterado recusado e reinício.
### Revisão jogável do M4

- A janela inteira é usada: a estação mostra mais mapa numa janela de outra proporção (sem faixas pretas), e o texto do terminal sai nítido na resolução da tela, com a escala inteira dos sprites mantida.
- O pinguim anda mais rápido e corre com Shift segurado.
- Computadores (CRT e terminais) voltam aos originais de 48x48, sem redução.
- Portão novo, com a animação de abrir; numa parede vertical ele aparece de lado (vista east).

### M4 — Context Is Everything

- `RoteadorEntrada`: um contexto por vez (Exploration, Dialogue, TerminalDocked, TerminalFullscreen, Pause), com as transições permitidas e o que cada tecla faz em cada um. No terminal, só F10 (voltar à estação), F11 (tela cheia ou acoplado) e F12 (pausa) são do jogo; Esc e o resto vão para o shell.
- O CRT abre o terminal por cima da estação, sem trocar de cena: acoplado na parte de baixo (a câmera desce para o pinguim continuar à vista) ou em tela cheia. Sair do terminal só o esconde (`ocultar`/`mostrar` no protocolo), e a sessão continua viva no laboratório até o `exit`.
- O CRT manda ao labd só o nome da missão. O labd resolve laboratório, usuário, host, título e objetivos, e `sessao_aberta` passa a trazer `titulo` e `objetivos`.
- Painel de objetivo no canto da tela, com o que o labd mandou; aparece na exploração e no terminal acoplado.
- Pausa com Esc (ou F12 no terminal): o mundo para e o terminal continua recebendo a saída do laboratório.
- Testes: unidade do roteador; estação com CRT, acoplado, tela cheia, F10, reabrir a mesma sessão, pausa, objetivo e `exit`; protocolo com título e objetivos; ponta a ponta confere que o contexto vem do labd.

### Terminal no Windows

- No Windows, a Godot inicia o labd dentro do WSL ([ADR 0011](docs/adr/0011-labd-no-wsl.md)); `tools/windows/preparar.cmd` instala as dependências, compila o labd e constrói a imagem.
- Se o labd falhar antes de abrir a sessão, reabrir o terminal tenta de novo; o aviso de erro quebra linha em vez de ser cortado.
- Se o laboratório parou (computador reiniciado ou WSL desligado por ociosidade), o labd o recria e prepara a missão de novo ao abrir a sessão; antes o terminal fechava sozinho.
- `.gitattributes`: arquivos sempre com LF (menos `.cmd`), para os scripts e o Containerfile funcionarem no Linux depois de um clone no Windows.

### Endurecimento do labd

- Cota de disco no laboratório: raiz só leitura e `/home`, `/srv`, `/tmp` e `/var/tmp` em tmpfs com teto (`Limites::discoMiB`, padrão 128 MiB), com o conteúdo da imagem copiado com dono e permissões ([ADR 0010](docs/adr/0010-disco-e-dono-do-laboratorio.md)).
- Podman rootless obrigatório: o labd confere em `podman info` que o Podman é rootless e que nenhum UID do contêiner vira root do host, e recusa se não for.
- Antes de reusar, executar, abrir sessão ou remover um laboratório pelo nome, o labd confere o rótulo `terminal-heroes=laboratorio`; a remoção usa o ID conferido.
- Testes: unidade das três regras e integração com Podman rootless real (cota, raiz só leitura, contêiner alheio intocado, recusa sem rootless). No CI, `TH_EXIGIR_ROOTLESS=1` faz um Podman rootful ser falha.
- Docs: ADR 0010, modelo de ameaças, nota sobre a dependência de POSIX no ADR 0004.

### M3 — The First Penguin

- Os cinco pinguins importados do PixelLab por `tools/sprites/importar.py`: uma folha 9x8 de células 64x64 por personagem, com os pés na mesma linha de base em todas as direções.
- `Pinguins` (SpriteFrames com `parado_<direção>` e `andar_<direção>`) e `Pinguim` (CharacterBody2D com colisão nos pés e movimento em 8 direções normalizado).
- Primeira sala da estação: paredes com colisão, câmera presa à sala, CRT que abre o terminal vivo, pinguim da estação que conversa e porta trancada da sala do servidor. WASD ou setas para andar; E ou espaço para interagir.
- A tela inicial agora entra na estação.
- Testes: `testes/estacao.gd` (física, colisão, câmera e interações), testes de unidade dos pinguins e do importador.
- Oito tilesets do PixelLab importados por `tools/tiles/importar_tiles.py`: as 47 máscaras do modelo 3x3 da Godot (2 montadas por quadrantes), variações giradas e espelhadas do chão e do alto cheio, e o tipo de cada terreno (`chao`, `parede`, `agua`) no manifesto ([tiles](docs/assets/tiles.md)).
- 85 objetos (alarmes, câmeras, terminais, CRT, rádio, portões, painel e cofres) importados por `tools/sprites/importar_objetos.py`, com o lugar de cada um (chão, parede ou porta) decidindo a colisão e cada categoria reduzida para a proporção certa ao lado do pinguim (alarmes e câmeras pequenos, cofre e terminal quase da altura dele, portão na largura da porta).
- `GerenciadorTiles`: TileSet montado do manifesto, com colisão nas paredes e na água, e máscara de vizinhança com a regra do blob.
- `GeradorMapa`: estação gerada por semente, com ilha, prédio dividido em salas, portas que sempre ligam as salas abertas sem passar pelo servidor trancado, e objetos que nunca fecham caminho. A estação passa a usar o mapa gerado.
- Testes: máscaras, colisão e variações das peças, determinismo e alcance do gerador em várias sementes, estação com parede, água, CRT, NPC, portão e painel; testes Python dos dois importadores no CI.

### M2 — The Living Terminal

- Laboratório em Debian 13 (trixie) slim, imagem `lab-debian:0.2`, com páginas de manual, `htop` e `tree`.
- Sessões de terminal por PTY no labd: portas `AbridorDeTerminais` e `CanalTerminal`, adaptador `processo/pty_posix`, `Laboratorio::abrirSessao` ([ADR 0008](docs/adr/0008-sessoes-por-pty-no-labd.md)).
- `labd lab sessao <nome> <usuário>`: terminal interativo no laboratório, com Ctrl+C e redimensionamento.
- Host do laboratório `antarctica` (`penguin@antarctica:~$`).
- Testes: `pty_posix` e sessão real no `integracao_podman` (cd persistente, Ctrl+C, resize, exit).
- libghostty-vt por sessão: porta `EmuladorTerminal`, módulo `sessao` (`SessaoTerminal`) e adaptador `vt/EmuladorGhostty`, atrás da opção `TH_GHOSTTY` do CMake (CI liga, com Zig 0.17.1).
- Protocolo local versão 1 por stdio (`labd servir`), JSON Lines com nlohmann/json ([ADR 0009](docs/adr/0009-protocolo-por-stdio.md)): sessões, teclas nomeadas, colar seguro, redimensionar, ocultar/mostrar, grade em trechos.
- Godot: o terminal vivo. Enter na tela inicial abre um bash de verdade no laboratório, com a grade desenhada, cores, cursor e teclado.
- Testes: `protocolo` (unidade), testes GDScript (`apps/godot/testes/rodar.gd`) e ponta a ponta Godot → labd → Podman → libghostty-vt no CI.
- Histórico e seleção: pedido `rolar` e campo `rolagem` na grade; na Godot, roda do mouse, Shift+PageUp/PageDown/Home/End, arrastar para selecionar, clique duplo na palavra e Ctrl+Shift+C para copiar. Digitar volta ao fim.
- Testes de programas de tela cheia na imagem real (`integracao_podman`, com libghostty-vt): `less`, `man`, `nano`, `vi`, `htop` e Ctrl+Z com `kill %1`.

### M1 — The First Process

- labd em camadas de portas e adaptadores (`nucleo`, `processo`, `laboratorio`, `app`), [ADR 0007](docs/adr/0007-arquitetura-hexagonal-e-fitness.md).
- Executor POSIX com vetor de argumentos, grupo de processos, prazo, limite de saída e entrada padrão.
- Laboratório Podman rootless: criar, executar como usuário, reiniciar, remover, limpar órfãos e construir a imagem.
- Imagem `environments/lab-debian` com base fixada por digest e o usuário `penguin`.
- CLI: `labd imagem construir` e `labd lab criar|executar|reiniciar|remover|limpar`.
- Testes de unidade, de integração contra Podman real (isolamento, limites, prazo, reset) e de fumaça.
- 11 fitness functions (camadas, ciclos, núcleo puro, processos sem shell, complexidade ciclomática, tamanho, parâmetros, cobertura por módulo) em `tools/painel/gerar.py`.
- Painel de arquitetura e guia de referência em HTML.

### M0 — Genesis

- ADRs 0001–0006: registro de decisões, Godot 4.7 + labd C++20, libghostty-vt, Podman antes de QEMU, shell nunca no host, validação por estado real.
- Modelo de ameaças, roadmap consolidado, direção de arte, auditoria dos sprites e rascunho do protocolo frontend ↔ labd.
- labd: validação de identificadores, montagem dos comandos do Podman com isolamento e limites, `--versao` e `--diagnostico`, testes no CTest.
- Projeto Godot 4.7 com configuração de pixel art (640×360, escala inteira, nearest) e tela inicial.
- CI: compilação sem warnings, testes do labd e checagem dos scripts GDScript.
