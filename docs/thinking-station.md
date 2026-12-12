# The Thinking Station

O trabalho segue a ordem abaixo. O cenário cooperativo de gerenciamento de processos fica para uma atualização posterior.

1. **Estabilidade e persistência (P0).** O descarte por identidade tem fila em disco, confirmação na tela de saves e execução em segundo plano. A conclusão de uma missão do jogo publica um checkpoint validado antes de avançar o save. O comando `labd campanha salvar ID MISSAO` também guarda o trabalho parcial enquanto a campanha está fechada. Ainda falta salvar automaticamente o trabalho parcial e reconciliar um reset interrompido.
2. **Continuidade pedagógica (P0).** O resultado da missão agora aparece imediatamente, com prioridade sobre os avisos de cada objetivo. Ainda falta exibir narrativa, tarefa completa, objetivo atual, conceitos e dicas progressivas em uma camada do jogo. Mostrar o aprendizado e oferecer a próxima atividade no próprio terminal. Preservar o contexto ao reabrir a bancada.
3. **The First Boot.** Prólogo opcional para o primeiro contato com jogos e computadores. Adicionar os perfis Filhote, Explorador e Veterano e iniciar o Manual do Pinguim.
4. **Terminal UX.** Ensinar navegação, busca e saída em man e less, distinguindo-as da rolagem do histórico. Introduzir modos, gravação e saída no Vim, com nano como alternativa. Verificar teclado físico ABNT2 e programas reais.
5. **Integração dos Brains.** Compartilhar contexto entre painel, NPCs e equipamentos. Generalizar o observador do rádio e experimentar comportamento determinístico com identidade e sessão próprias.
6. **Living Terminals.** Declarar programas iniciais permitidos no manifesto. Primeiro caso: um arquivo de configuração já aberto no Vim, com instruções e validação pelo estado real.

## Checkpoint manual

Feche a campanha antes de executar `labd campanha salvar ID MISSAO` no mesmo Linux ou WSL que executa o labd. Use o campo `campanha` do JSON e o nome da missão no manifesto, como `who-am-i`. Abra a bancada como de costume. Se o laboratório estiver parado, o labd restaura o último checkpoint gravado. Campanhas sem checkpoint mantêm o aviso de recuperação indisponível.

O checkpoint inclui `/home` e `/srv`, com donos numéricos, permissões, ACLs e links. As áreas temporárias, os processos e o estado do terminal ficam fora. O arquivo tem limite de 32 MiB e fica no diretório privado `terminal-heroes-checkpoints` sob `XDG_STATE_HOME` ou `~/.local/state`. A captura usa o contêiner rootless. A restauração extrai os dados dentro de um laboratório novo com as mesmas cotas e a raiz somente leitura.

A publicação substitui o checkpoint anterior após sincronizar os dados. Falha durante a captura mantém o anterior. Um marcador em disco permite repetir a restauração se ela for interrompida com o contêiner parcialmente preenchido. Reset da missão e descarte da campanha removem seus checkpoints. O estado de uma máquina ainda em uso tem prioridade sobre o checkpoint.

## Checkpoint de conclusão

Quando todos os objetivos passam no laboratório da campanha, o labd captura os arquivos de trabalho e valida o conteúdo capturado em outro contêiner rootless com as mesmas restrições. Essa etapa roda separada das sondagens da estação e ocorre uma vez por missão por conexão. O terminal continua disponível e o rádio continua recebendo leituras enquanto a cópia é conferida. A conquista só chega à estação depois que o checkpoint é publicado em disco e só avança o mundo quando o JSON também é gravado.

Se a captura ultrapassar 32 MiB, a cópia não passar ou a gravação falhar, o painel continua exibindo os objetivos verificados e informa que os arquivos não foram guardados. O labd permite nova tentativa após um intervalo curto. Se o processo terminar depois da publicação e antes de gravar o JSON, o checkpoint continua disponível e a próxima validação pode confirmar a conquista. Se a gravação do JSON falhar após um reset do Linux, o aviso continua visível e a reconciliação durável ainda é necessária.

O teste integrado confirma que a conclusão fica bloqueada enquanto o checkpoint ultrapassa o limite, que a retirada do arquivo excedente permite confirmar a conquista e que há um checkpoint publicado quando a resposta de conclusão chega. Os testes anteriores de parada, ACLs, recuperação, isolamento, reset e descarte também continuam rodando.

Os checkpoints automáticos deste incremento cobrem a primeira conclusão de cada missão por conexão. Alterações depois disso e atividades ainda incompletas podem ser guardadas com o comando manual. O ambiente Linux pode voltar a falhar depois de uma conquista já confirmada.
