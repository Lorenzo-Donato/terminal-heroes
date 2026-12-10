# 0013. Terminal pelo teclado: atalhos do emulador separados dos do shell, busca e seleção na libghostty-vt

- **Status:** proposto
- **Data:** 2026-12-10

## Contexto

A Operation: Keyboard First pede que uma missão inteira possa ser jogada sem o mouse, que a saída antiga possa ser consultada, procurada e copiada pelo teclado e que os programas do Linux se comportem como num terminal de verdade. "O jogador deve enfrentar os desafios do Linux, jamais os desafios da interface."

O terminal tinha atalhos pensados para quem vem do Windows (Ctrl+V colava sempre), que roubavam teclas do Bash e do Vim (Ctrl+V é a inserção literal do Readline e o bloco visual do Vim). Rolar o histórico só funcionava por página, copiar só pegava o que estava na tela e a saída nova arrastava a vista para o fim.

## Decisão

**Duas famílias de teclas que não se misturam.** O emulador (a Godot) só fica com:

- combinações com **Ctrl+Shift** (C, V, F, Espaço, H, P, = e +), como no Kitty e no GNOME Terminal;
- **Shift** com teclas de rolagem (PgUp, PgDn, ↑, ↓, Home, End), e só quando há histórico acima da tela. Na tela alternativa (Vim, Less, Nano em tela cheia), elas vão ao programa;
- **Ctrl+=, Ctrl+- e Ctrl+0** para a letra, como no Ghostty;
- as teclas do jogo que já existiam (F1, F10, F11 e F12).

Todo o resto vai ao programa: Ctrl+C, Ctrl+D, Ctrl+Z, Ctrl+R, Ctrl+V, Ctrl+W, Ctrl+B do tmux, Ctrl+_ (desfazer), Ctrl+Espaço (marca), Ctrl+\\, Alt e AltGr, Tab, setas, Home e End. O labd passou a traduzir Ctrl com símbolo (`_`, `@`, `[`, `\`, `]`, `^`, `/`, Espaço) para os mesmos bytes que o xterm manda. A única exceção é Ctrl+C com texto selecionado, que copia (sem seleção é o SIGINT de sempre). Quem quiser o comportamento puro desliga isso em Configurações.

**Não reimplementar o que a libghostty-vt já faz.** O pedido diz para não simular funcionalidades do Bash, do Readline ou da libghostty-vt. Por isso:

- a **busca** usa a API de busca da biblioteca (`ghostty_search_*`): ela procura na tela ativa e no histórico, mantém os resultados quando o termo não muda, rola a vista até a ocorrência e diz "k de n". O labd só traduz a ocorrência selecionada para linha e coluna (`EmuladorTerminal::buscar`);
- **colar** passa por `ghostty_paste_encode`, que respeita o bracketed paste (modo 2004) e troca bytes de controle por espaços. O filtro do labd (`textoSeguro`) continua antes dele, como segunda camada;
- a **vista fixa** com saída nova é da própria biblioteca. A `SessaoTerminal` só corrige se um emulador pular para o fim, o que o falso dos testes faz de propósito;
- histórico de comandos, Ctrl+R e edição de linha continuam sendo do Bash e do Readline.

**Copiar além da tela** pede ao labd o texto das linhas (`trecho`), lido pela própria vista do emulador, página a página, sem uma segunda cópia da saída. A resposta tem teto de 20.000 linhas e 1 MiB.

**Seleção pelo teclado** (Ctrl+Shift+Espaço) é um cursor próprio do emulador, como o copy mode do tmux: hjkl ou setas, 0 e $, g e G, PgUp e PgDn, v marca, y copia. Nada vai ao shell enquanto ele está aberto.

**Feedback separado da saída do shell.** Avisos do emulador (nova saída abaixo, histórico, modo de seleção), a barra de busca e a referência de atalhos (Ctrl+Shift+H) são desenhados por cima, com fundo próprio, e nunca entram na grade. O modo purista (Ctrl+Shift+P) recolhe o painel de objetivos e a linha de atalhos; F1 mostra o painel por alguns segundos.

**Preferências salvas:** letra, estilo do cursor e se ele pisca, contraste alto, modo purista, Ctrl+C copiando e linhas de histórico (`labd servir --historico N`, de 1.000 a 100.000; o padrão segue 10.000).

## Alternativas consideradas

- **Busca no labd sobre o texto do histórico:** foi a primeira versão. Funciona, mas duplica o que a biblioteca já oferece e perde o que ela faz melhor: busca incremental e resultados na tela alternativa. Ficou descartada pelo pedido de não simular a libghostty-vt.
- **Seleção e cópia pela API de seleção da libghostty-vt (`selection.h` e `formatter.h`):** é o caminho natural para o futuro. Hoje a seleção vive na Godot (o mouse já funcionava assim) e o labd só entrega o texto das linhas. Mudar para a seleção da biblioteca exige levar cada movimento do cursor ao labd, um vai e volta por tecla.
- **Atalhos configuráveis tecla a tecla:** viraria uma tela de configuração grande para pouca gente. A escolha que importa (Ctrl+C copiar ou não) virou uma opção.

## Consequências

- Ctrl+V deixou de colar. Quem vem do Windows usa Ctrl+Shift+V ou o botão direito. A referência de atalhos e a linha de dicas dizem isso.
- A grade continua indo inteira a cada mudança de tela. Diferenças por linha ficam para quando um volume grande de saída pesar de verdade.
- Testes novos: os atalhos e a matriz de teclas do shell (`rodar.gd`), o terminal de verdade com um cliente falso (o que cada tecla vira no protocolo), o modo de seleção, a busca e a colagem na biblioteca (`emulador_ghostty`, no CI), o modo purista e as preferências (`estacao.gd`).
