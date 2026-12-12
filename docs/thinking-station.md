# The Thinking Station

O trabalho segue a ordem abaixo. O cenário cooperativo de gerenciamento de processos fica para uma atualização posterior.

1. **Estabilidade e persistência (P0).** O descarte por identidade tem fila em disco, confirmação na tela de saves e execução em segundo plano. O isolamento entre slots exercitado em Podman foi entregue nos PRs #53 e #55. Faltam persistência do Linux após parada do contêiner, recuperação do estado e coordenação entre o save do jogo e a confirmação de gravação do laboratório.
2. **Continuidade pedagógica (P0).** O resultado da missão agora aparece imediatamente, com prioridade sobre os avisos de cada objetivo. Ainda falta exibir narrativa, tarefa completa, objetivo atual, conceitos e dicas progressivas em uma camada do jogo. Mostrar o aprendizado e oferecer a próxima atividade no próprio terminal. Preservar o contexto ao reabrir a bancada.
3. **The First Boot.** Prólogo opcional para o primeiro contato com jogos e computadores. Adicionar os perfis Filhote, Explorador e Veterano e iniciar o Manual do Pinguim.
4. **Terminal UX.** Ensinar navegação, busca e saída em man e less, distinguindo-as da rolagem do histórico. Introduzir modos, gravação e saída no Vim, com nano como alternativa. Verificar teclado físico ABNT2 e programas reais.
5. **Integração dos Brains.** Compartilhar contexto entre painel, NPCs e equipamentos. Generalizar o observador do rádio e experimentar comportamento determinístico com identidade e sessão próprias.
6. **Living Terminals.** Declarar programas iniciais permitidos no manifesto. Primeiro caso: um arquivo de configuração já aberto no Vim, com instruções e validação pelo estado real.

## Critérios para a próxima etapa de persistência

As áreas graváveis atuais usam tmpfs com limites. A identidade da campanha e o JSON persistem, mas um contêiner parado perde o conteúdo dessas áreas. A recuperação deve restaurar o último estado confirmado ou avisar quando ele estiver indisponível, inclusive para contêineres de versões anteriores.

Uma conquista só avança o mundo quando o JSON é gravado. Se a gravação falhar, o jogo informa a falha e conserva o progresso anterior. Após um reset do Linux, uma falha ao gravar o JSON também fica visível. A recuperação desse intervalo entre Linux e JSON ainda precisa de coordenação durável.

Investigar checkpoints por campanha e missão, com dados limitados e captura e restauração dentro do isolamento do contêiner. O labd deve publicar uma geração completa antes de aceitar progresso dependente dela. É preciso coordenar captura, reset e descarte sob a trava da campanha, preservar autoria e permissões e manter os limites de armazenamento. Validar com interrupção entre gravações, arquivos grandes, links, restauração após parada e regressões entre slots. O ambiente Linux pode voltar a falhar depois de uma conquista já confirmada.
