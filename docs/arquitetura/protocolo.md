# Protocolo frontend ↔ labd

Estado: **implementado e testado** (versão 1, M2). Código em `libs/labd/src/protocolo/` e `apps/godot/scripts/terminal/`.

## Transporte

- A Godot inicia o labd como processo filho (`labd servir`, ou `labd servir --historico N` para guardar de 1.000 a 100.000 linhas de histórico por terminal, via `OS.execute_with_pipe`) e conversa pelo stdin/stdout dele ([ADR 0009](../adr/0009-protocolo-por-stdio.md)). Nenhum socket é aberto: só os dois processos enxergam o canal.
- Mensagens JSON, uma por linha (JSON Lines), UTF-8. O stdout do labd é só do protocolo; diagnósticos vão para o stderr.
- Dados binários do terminal nunca passam crus: o labd envia o estado da grade, já interpretado pela libghostty-vt.
- Quando o stdin fecha (a Godot saiu), o labd encerra as sessões e termina. O laboratório continua existindo, então o progresso dentro dele não se perde.

## Princípio de autorização

O frontend envia o nome da missão e, ao abrir um PC identificado, o ID físico do terminal. O labd resolve laboratório, host e conta Linux pelo manifesto. PCs da mesma missão compartilham o laboratório e mantêm PTYs distintos. A Godot mantém o contexto por PC e recebe grades e validações pelo ID da sessão. Campos como usuário, imagem ou comando nunca são aceitos do frontend, e campos extras são ignorados.

## Limites

| O quê | Limite |
| --- | --- |
| Linha recebida | 64 KiB (maiores são descartadas e respondidas com `erro`) |
| Texto de `teclar` | 16 KiB |
| Sessões abertas | 4 |
| Leituras do PTY por ciclo | 16, para que um programa que não para de escrever (`yes`) não trave o labd |

## Mensagens

| Direção | Tipo | Campos |
| --- | --- | --- |
| jogo → labd | `ola` | `versao` (1). Precisa ser a primeira. |
| labd → jogo | `ola` | `versao`, `labd` (versão do labd) |
| jogo → labd | `abrir_sessao` | `missao`, `colunas`, `linhas` e `terminal` opcional. O manifesto do labd escolhe a conta Linux |
| labd → jogo | `sessao_aberta` | `sessao`, `host`, `titulo`, `objetivos` (lista de textos), `validavel` (o labd sabe conferir os objetivos), `colunas`, `linhas`. Inclui `missao`, `terminal`, `usuario` e `papel` ao abrir um perfil da estação |
| jogo → labd | `teclar` | `sessao` e **ou** `texto` (digitado) **ou** `tecla` (nome) com `modificadores` (`ctrl`, `alt`, `shift`) |
| jogo → labd | `colar` | `sessao`, `texto` |
| jogo → labd | `redimensionar` | `sessao`, `colunas`, `linhas` |
| jogo → labd | `rolar` | `sessao` e **ou** `linhas` (inteiro; negativo sobe no histórico, até ±10.000) **ou** `fim: true` (volta ao fim) |
| jogo → labd | `buscar` | `sessao`, `texto` (até 256 bytes; maiúsculas e minúsculas ASCII iguais), `para_cima` (padrão `true`: para o conteúdo mais antigo; `false`: para o mais novo). Quem procura é a libghostty-vt ([ADR 0013](../adr/0013-terminal-pelo-teclado.md)); o mesmo termo de novo vai à ocorrência seguinte, e a vista rola até ela |
| labd → jogo | `busca` | `sessao`, `texto`, `linha` (no histórico, como `rolagem`; -1 se não achou), `coluna`, `comprimento`, `indice` (de 1, a mais antiga, até `total`), `total` |
| jogo → labd | `trecho` | `sessao`, `de`, `ate` (linhas do histórico, contadas do topo) |
| labd → jogo | `trecho` | `sessao`, `de`, `linhas` (texto de cada linha, sem espaços à direita; até 20.000 linhas e 1 MiB) |
| jogo → labd | `ocultar` / `mostrar` | `sessao`. Oculta, a sessão continua viva, mas não manda grade; `mostrar` manda a grade atual. |
| jogo → labd | `fechar` | `sessao` |
| jogo → labd | `encerrar` | Disponível quando `ola` anuncia `encerramento: true`. Fecha os PTYs e tenta guardar o trabalho pendente antes de liberar a trava da campanha |
| jogo → labd | `validar` | `missao` e `sessao` opcional. O labd confere os objetivos no laboratório, de fora da sessão do jogador ([ADR 0006](../adr/0006-validacao-por-estado-de-fora.md)). Roda em segundo plano: o terminal continua respondendo, a resposta chega quando acabar, e pedidos que chegam no meio viram uma só conferência a mais |
| labd → jogo | `validacao` | `missao`, `objetivos` (um booleano por objetivo), `completa`, `observados` (quando disponível), `sondas` (leituras nomeadas declaradas no manifesto), `revisao` (ordem de publicação na conexão) e `sessao` se informada no pedido. Durante a gravação da conclusão, `checkpoint_pendente` vale verdadeiro. Em caso de falha, `erro_checkpoint` traz o diagnóstico. Nos dois casos `completa` é falso, e as sondas continuam disponíveis. O labd descarta a resposta se a sessão tiver encerrado |
| jogo → labd | `reiniciar` | `missao`. Fecha as sessões da missão (cada uma recebe `sessao_encerrada`) e volta o laboratório ao estado inicial do manifesto |
| labd → jogo | `missao_reiniciada` | `missao` |
| labd → jogo | `grade` | `sessao`, `revisao`, `colunas`, `linhas`, `cursor` (`coluna`, `linha`, `visivel`), `rolagem` (`total`, `deslocamento`, `visivel`) e **ou** `conteudo` (grade completa) **ou** `alteradas` (lista incremental de `{"i", "t"}` com apenas as linhas modificadas). `alternativa: true` indica a tela de um programa interativo, quando ativa |
| labd → jogo | `falha_autosave` | `motivo`. A gravação de trabalho parcial permanece na fila para nova tentativa |
| labd → jogo | `sessao_encerrada` | `sessao`, `codigo` (código de saída do shell) |
| labd → jogo | `erro` | `motivo` |

A revisão de uma validação é comum às bancadas que usam a mesma conexão. A Godot só entrega revisões crescentes e reinicia a contagem quando conecta outro labd. Validações de um labd anterior continuam disponíveis enquanto a conexão não recebeu uma revisão. Quando `observados` identifica um objetivo inconclusivo, o painel conserva a última observação confirmada. A reação de objetivo cumprido depende de uma transição confirmada de pendente para cumprido.

As `sondas` são verificações opcionais do manifesto com as mesmas restrições de conta, caminho e tempo dos objetivos. Elas descrevem o estado presente de equipamentos, sem alterar a conquista persistida. Uma leitura inconclusiva omite o nome correspondente do mapa; o frontend não a interpreta como falha confirmada. A estação pode pedir `validar` sem `sessao` depois que o PTY fecha, usando o laboratório já criado.

Teclas com nome: `Enter`, `Backspace`, `Tab`, `Escape`, setas (`Up`, `Down`, `Left`, `Right`), `Home`, `End`, `Insert`, `Delete`, `PageUp`, `PageDown`, `F1` a `F12`, letras `a` a `z` (para Ctrl+C, Ctrl+D, Ctrl+Z) e, com Ctrl, `Space`, `@`, `[`, `\`, `]`, `^`, `_` e `/` (Ctrl+Espaço é a marca do Readline, Ctrl+_ desfaz). O labd traduz para as sequências do xterm.

Texto digitado ou colado passa por um filtro: quebras de linha viram Enter e caracteres de controle, ESC incluído, são descartados. Colar ainda passa pelo codificador de colagem da libghostty-vt, que põe o texto entre `ESC[200~` e `ESC[201~` quando o programa ligou o bracketed paste (modo 2004): o Bash não executa linha por linha um texto colado com várias linhas. Colar não consegue injetar sequências de escape no terminal.

### A grade

`conteudo` tem uma lista por linha. Cada linha é uma lista de **trechos** com o mesmo estilo:

```json
{"c": 0, "t": "penguin@antarctica", "f": "#85c78a", "e": 1}
```

| Campo | Significado |
| --- | --- |
| `c` | coluna inicial |
| `t` | texto (UTF-8) |
| `f`, `b` | cor do texto e do fundo em `#rrggbb`; ausente = cor padrão do tema |
| `e` | bits de estilo: 1 negrito, 2 itálico, 4 fraco, 8 sublinhado, 16 inverso, 32 riscado, 64 invisível |
| `l` | 2 para caractere largo (emoji, CJK), que ocupa duas colunas |

`rolagem` diz onde a vista está no histórico de 10.000 linhas, contado do topo: `total` linhas ao todo, a primeira visível é `deslocamento` e a tela tem `visivel` linhas. A vista está no fim quando `deslocamento + visivel >= total`. Com a vista no histórico, o cursor vem com `visivel: false`, a saída nova não puxa a vista, e qualquer `teclar` ou `colar` a traz de volta ao fim. Programas de tela cheia (`less`, `vim`) usam a tela alternativa, que não tem histórico: lá `rolar` não muda nada.

A seleção e a cópia ficam na Godot, sobre a grade: o labd não guarda seleção. A Godot guarda a seleção em (coluna, linha do histórico), então ela acompanha o texto quando a tela rola, e copia as linhas que estão na vista.

Células em branco sem cor de fundo não viram trecho. A `revisao` só cresce. Uma grade nova só é enviada quando ela muda e a sessão está visível. Na abertura, ao reexibir com `mostrar`, ao redimensionar ou quando metade ou mais das linhas mudam, o labd envia a grade completa em `conteudo`; nas demais atualizações com mesmas dimensões, envia apenas as linhas modificadas em `alteradas` (`[{"i": indice, "t": [...]}]`), reduzindo o tráfego de 1 linha em 80×24 de ~2 KiB para ~110 bytes.

## Exemplo

```text
→ {"tipo":"ola","versao":1}
← {"labd":"0.1.0","tipo":"ola","versao":1}
→ {"tipo":"abrir_sessao","missao":"treino","colunas":80,"linhas":24}
← {"colunas":80,"host":"antarctica","linhas":24,"objetivos":["Descubra quem você é: whoami","Veja onde você está: pwd","Olhe o que tem aqui: ls"],"sessao":1,"tipo":"sessao_aberta","titulo":"Primeiro contato"}
← {"colunas":80,"conteudo":[[{"c":0,"t":"penguin@antarctica:~$"}],[],...],"cursor":{...},"tipo":"grade",...}
→ {"tipo":"teclar","sessao":1,"texto":"ls"}
→ {"tipo":"teclar","sessao":1,"tecla":"Enter","modificadores":[]}
```

## Próximos passos

- Codificar teclas com o codificador da libghostty-vt, que conhece os modos do terminal (cursor de aplicação, protocolo de teclado Kitty).
- Windows: named pipe ou o mesmo stdio (M6).
