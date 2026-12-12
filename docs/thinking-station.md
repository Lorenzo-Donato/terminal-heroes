# The Thinking Station

O trabalho segue a ordem abaixo. O cenário cooperativo de gerenciamento de processos fica para uma atualização posterior.

1. **Estabilidade e persistência (P0).** O descarte por identidade tem fila em disco, confirmação na tela de saves e execução em segundo plano. O comando `labd campanha salvar ID MISSAO` guarda os arquivos de trabalho e permite recuperá-los na próxima abertura após a parada do contêiner. Faltam gravação automática pelo jogo e coordenação entre o JSON e a confirmação do checkpoint.
2. **Continuidade pedagógica (P0).** O resultado da missão agora aparece imediatamente, com prioridade sobre os avisos de cada objetivo. Ainda falta exibir narrativa, tarefa completa, objetivo atual, conceitos e dicas progressivas em uma camada do jogo. Mostrar o aprendizado e oferecer a próxima atividade no próprio terminal. Preservar o contexto ao reabrir a bancada.
3. **The First Boot.** Prólogo opcional para o primeiro contato com jogos e computadores. Adicionar os perfis Filhote, Explorador e Veterano e iniciar o Manual do Pinguim.
4. **Terminal UX.** Ensinar navegação, busca e saída em man e less, distinguindo-as da rolagem do histórico. Introduzir modos, gravação e saída no Vim, com nano como alternativa. Verificar teclado físico ABNT2 e programas reais.
5. **Integração dos Brains.** Compartilhar contexto entre painel, NPCs e equipamentos. Generalizar o observador do rádio e experimentar comportamento determinístico com identidade e sessão próprias.
6. **Living Terminals.** Declarar programas iniciais permitidos no manifesto. Primeiro caso: um arquivo de configuração já aberto no Vim, com instruções e validação pelo estado real.

## Checkpoint manual

Feche a campanha antes de executar `labd campanha salvar ID MISSAO` no mesmo Linux ou WSL que executa o labd. Use o campo `campanha` do JSON e o nome da missão no manifesto, como `who-am-i`. Abra a bancada como de costume. Se o laboratório estiver parado, o labd restaura o último checkpoint gravado. Campanhas sem checkpoint mantêm o aviso de recuperação indisponível.

O checkpoint inclui `/home` e `/srv`, com donos numéricos, permissões, ACLs e links. As áreas temporárias, os processos e o estado do terminal ficam fora. O arquivo tem limite de 32 MiB e fica no diretório privado `terminal-heroes-checkpoints` sob `XDG_STATE_HOME` ou `~/.local/state`. A captura usa o contêiner rootless. A restauração extrai os dados dentro de um laboratório novo com as mesmas cotas e a raiz somente leitura.

A publicação substitui o checkpoint anterior após sincronizar os dados. Falha durante a captura mantém o anterior. Um marcador em disco permite repetir a restauração se ela for interrompida com o contêiner parcialmente preenchido. Reset da missão e descarte da campanha removem seus checkpoints. O estado de uma máquina ainda em uso tem prioridade sobre o checkpoint.

Uma conquista só avança o mundo quando o JSON é gravado. Se a gravação falhar, o jogo informa a falha e conserva o progresso anterior. Após um reset do Linux, uma falha ao gravar o JSON também fica visível. A recuperação desse intervalo entre Linux e JSON ainda precisa de coordenação durável.

Para automatizar, ligar o checkpoint às atividades do jogador e medir o impacto na latência. O labd deve publicar uma geração completa antes de confirmar progresso dependente dela. O ambiente Linux pode voltar a falhar depois de uma conquista já confirmada.
