# Playtest do turno polar

Use um slot novo e alterne entre PT e EN em duas partidas. No primeiro percurso, deixe a pessoa descobrir os comandos pelo painel. Anote onde ela pediu ajuda, o que esperava ver e o que entendeu da resposta.

1. Escolha Filhote. No primeiro CRT, pressione F1 duas vezes. Depois de salvar o sinal, confira se o painel volta ao passo atual. Entre em `~/treino` e crie `pasta.txt` ali por engano. Tente corrigir a entrega seguindo a mensagem de Kernel. Verifique se consegue listar apenas os dois arquivos pedidos mesmo com esse arquivo extra.
2. Num teclado ABNT2, experimente `echo 'ç / ? | ~ < > & $ !'`. Confira os caracteres, alterne F11, leia o painel com Ctrl+Shift+PgDn e volte com F10. Repita em modo purista. Veja se T continua digitando texto no shell.
3. Na estação, pressione T. Visite a taberna e use E na escada sul. Na mina, leia as duas falas no seu ritmo. Escolha explorar e abra o CRT com E. Observe o aquecedor antes e depois do segundo comando. Pressione Enter após cada linha.

   ```bash
   ps -p $$ -o comm= > ~/shell.txt
   sleep 600 &
   ps -p $! -o args= > ~/vigia.txt
   ```

4. Aguarde o relatório, pressione F10 e observe a luz, os trilhos, a chegada de Bruma com a chaleira durante o dia e a conversa ambiente. No mesmo shell, se o temporizador ainda for o último trabalho iniciado, use `kill $!`. Confira se a mina esfria, a chaleira some, Bruma volta à taberna, a reação de queda toca uma única vez e a conquista continua. Fale com Sol e confira que ela distingue o relatório salvo do vigia parado. Ligue de novo com `sleep 600 &` e confirme que a mina aquece sem repetir a cena de calor.
5. Às 18h, procure as duas na taberna, ouça a conversa e fale com Bruma. Tente repetir o presente. Salve pelo menu, recarregue e confira dia, amizade, diário e arquivos. A leitura do aquecedor volta a desconhecida até nova confirmação do laboratório, sem repetir as cenas anteriores da mina. Ao virar o dia, o chá fica disponível de novo.

O laboratório admite quatro sessões simultâneas. Use `exit` numa bancada ociosa para liberar uma vaga. F10 mantém a sessão aberta.
