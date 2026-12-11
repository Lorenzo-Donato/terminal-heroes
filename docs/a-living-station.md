# A Living Station

## The Silent Radio

A luz do rádio mostra o estado do equipamento. Vermelho indica ausência de portadora. Âmbar indica portadora presente com configuração fora do nominal. Azul indica recuperação aguardando confirmação. Verde indica operação confirmada. Cinza indica falta de leitura confiável.

O CRT mostra o relatório solicitado e as dicas progressivas. Na exploração, F1 continua disponível enquanto houver uma bancada no painel. O técnico dá contexto e o próprio rádio informa o estado atual. O primeiro reparo confirmado mostra uma vinheta com o rádio da estação. A conclusão explica o que a calibração resolveu e como a leitura de logs se aplica a serviços reais. Os sinais sonoros podem ser desligados nas configurações.

A frequência e a configuração nominal vêm de verificações sobre arquivos do laboratório Linux. A sonda de portadora é declarativa e roda como `penguin`. O acesso do labd e os limites do contêiner continuam os mesmos. O resultado das sondas é independente dos objetivos que registram a conquista. Desfazer o reparo muda a luz e a fala do técnico, enquanto a conquista permanece no save.

Depois de iniciar a missão ou carregar um save com a conquista, a estação pode observar o laboratório existente mesmo com o terminal escondido ou encerrado. O mesmo cliente do labd faz as consultas. A sondagem sem PTY é mais espaçada e não inicia um laboratório. Falhas de leitura ou perda de comunicação produzem o estado desconhecido.

## Teclado e idioma

O menu **Configurações → Terminal e atalhos** oferece dois perfis para F1/F10/F11/F12. No segundo perfil, Ctrl+Shift reserva essas teclas para o jogo e as teclas F sem modificadores ficam à disposição do programa. A faixa do terminal e Ctrl+Shift+H mostram o perfil ativo. Esc continua chegando a programas como Vim e Less. Os testes cobrem entrada Unicode e AltGr no formato Ctrl+Alt usado no Windows.

A escolha de idioma salva no menu também vale para o briefing, os objetivos, as dicas, a explicação e as novas mensagens de rádio, além dos atalhos desta entrega. Os logs Linux e os caminhos dos arquivos continuam autênticos. O restante da campanha e do menu ainda contém textos legados em português.

## Medição do terminal

Execute `godot --headless --path apps/godot --script res://testes/perfil_terminal.gd`. A carga de 80 × 24 células tem três trechos por linha e alterna 12 redesenhos do cursor e 12 mudanças numa única linha.

| Atualização | Linhas reconstruídas antes | Linhas reconstruídas depois |
| --- | ---: | ---: |
| Cursor | 288 | 0 |
| Saída em uma linha | 288 | 12 |

A grade sintética ocupa 1.988 bytes por mensagem JSON Lines. A mudança retém os comandos de desenho dos trechos por linha na Godot. Seleção, cursor, rolagem e avisos continuam em uma camada independente. A medição conta trabalho de desenho no frontend, sem inferir FPS ou latência do WSL.

Continua como trabalho futuro medir tráfego e latência em sessões longas de Vim, Less e Tmux antes de propor deltas no protocolo. Uma tela de remapeamento tecla por tecla, a tradução do restante da campanha, as explicações pós-missão para outros reparos e o playtest em um teclado ABNT2 físico também ficam para próximas etapas.
