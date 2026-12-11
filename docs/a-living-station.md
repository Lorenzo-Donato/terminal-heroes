# A Living Station

## The Silent Radio

A luz do rádio mostra o estado do equipamento. Vermelho indica ausência de portadora. Âmbar indica portadora presente com configuração fora do nominal. Azul indica recuperação aguardando confirmação. Verde indica operação confirmada. Cinza indica falta de leitura confiável.

O CRT mostra o relatório solicitado e as dicas progressivas. Na exploração, F1 continua disponível enquanto houver uma bancada no painel. O técnico dá contexto e o próprio rádio informa o estado atual. O primeiro reparo confirmado mostra uma vinheta com o rádio da estação. A conclusão explica o que a calibração resolveu e como a leitura de logs se aplica a serviços reais. Os sinais sonoros podem ser desligados nas configurações.

A frequência e a configuração nominal vêm de verificações sobre arquivos do laboratório Linux. A sonda de portadora é declarativa e roda como `penguin`. O acesso do labd e os limites do contêiner continuam os mesmos. O resultado das sondas é independente dos objetivos que registram a conquista. Desfazer o reparo muda a luz e a fala do técnico, enquanto a conquista permanece no save.

Depois de iniciar a missão ou carregar um save com a conquista, a estação pode observar o laboratório existente mesmo com o terminal escondido ou encerrado. O mesmo cliente do labd faz as consultas. A sondagem sem PTY é mais espaçada e não inicia um laboratório. Falhas de leitura ou perda de comunicação produzem o estado desconhecido.

## Teclado e idioma

O menu **Configurações → Terminal e atalhos** oferece dois perfis para F1/F10/F11/F12. No segundo perfil, Ctrl+Shift reserva essas teclas para o jogo e as teclas F sem modificadores ficam à disposição do programa. A faixa do terminal e Ctrl+Shift+H mostram o perfil ativo. Esc continua chegando a programas como Vim e Less. Os testes cobrem entrada Unicode e AltGr no formato Ctrl+Alt usado no Windows.

A escolha de idioma salva no menu cobre os botões, as configurações, os saves, os textos das oito missões, as apresentações, os objetivos, as dicas, as falas e os resumos da campanha, as interações da estação, a referência de atalhos e os avisos novos do terminal. O lab oferece instruções inglesas correspondentes, incluindo a mensagem do shell inicial. Os logs, os nomes de arquivos e os comandos Linux continuam autênticos. `tools/ci/checar_missoes.py` confere que todo manifesto tem a mesma quantidade de traduções e que as instruções inglesas cabem em 44 colunas. Ainda podem aparecer diagnósticos em português vindos diretamente do labd.

## Medição do terminal

Execute `godot --headless --path apps/godot --script res://testes/perfil_terminal.gd`. A carga de 80 × 24 células tem três trechos por linha e alterna 12 redesenhos do cursor e 12 mudanças numa única linha.

| Atualização | Linhas reconstruídas antes | Linhas reconstruídas depois |
| --- | ---: | ---: |
| Cursor | 288 | 0 |
| Saída em uma linha | 288 | 12 |

A grade sintética ocupa 1.988 bytes por mensagem JSON Lines. A mudança retém os comandos de desenho dos trechos por linha na Godot. Seleção, cursor, rolagem e avisos continuam em uma camada independente.

### Sessão gráfica integrada

`TH_LABD=/caminho/do/labd godot --path apps/godot --max-fps 60 --script res://testes/perfil_integrado.gd` mede quadros ociosos, tempo entre comando e eco, saída de 4.000 linhas e volume das grades recebidas. Uma execução em 11 de dezembro de 2026 no WSLg, X11, Mesa llvmpipe, Godot 4.7.2, limite de 60 FPS e labd compilado com Ghostty produziu:

| Medida | Resultado |
| --- | ---: |
| FPS observado ao final | 59 |
| Quadro ocioso p50 / p95 | 16,65 / 30,72 ms |
| Saída longa, intervalo de quadros p50 / p95 | 16,53 / 16,53 ms |
| Eco de comando p50 / p95 | 44,47 / 50,04 ms |
| 4.000 linhas recebidas | 49,83 ms |
| Grades recebidas / bytes das grades | 24 / 35.632 |

É uma amostra local com renderizador Mesa por software e WSLg. O CI não usa esses números como limite de aprovação, e eles não representam uma GPU nativa. A métrica de eco inclui shell, transporte e atualização da grade. O perfil não prova menor tráfego de rede; grades JSON Lines completas continuam sendo o protocolo.

### Verificação da vinheta e do áudio

`TH_SCREENSHOT=/tmp/estacao.png godot --path apps/godot --script res://testes/captura_estacao.gd` renderiza a estação e salva uma captura de teste. A captura mostrou o rádio e Aurora sob a vinheta, sem cobrir o técnico. A fala restaurada fica para a próxima conversa com o pinguim. No WSLg, Godot caiu no driver de áudio mudo porque ALSA/PulseAudio não estão instalados; a composição das amostras PCM e os testes da estação passam, mas o som audível precisa ser conferido no Windows.

Ajustes por tecla, deltas de protocolo e ensaios longos em Vim, Less e Tmux permanecem para uma medição posterior. O ABNT2 físico ainda precisa de uma passada manual; o teste automatizado cobre AltGr e Unicode pelo evento `Ctrl+Alt` do Windows.

Para a passada física em Windows, rode Godot_v4.7.2-stable_win64_console.exe --path apps/godot --script res://testes/teclado_abnt2.gd. O script usa um arquivo de save e configurações exclusivos por processo. No CRT, digite echo 'á é í ó ú ã õ â ê ô ç ° § / ? @ | \ ~' e confira cada caractere na saída. Depois experimente Ctrl+Shift+H, F11, F12 e F10. Confirme que a referência abre, a tela cheia alterna, a pausa responde e F10 volta à estação. Repita um comando com AltGr+Q e AltGr+E. Feche a janela para encerrar o labd.
