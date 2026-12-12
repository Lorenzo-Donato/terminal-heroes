# The Thinking Station

O trabalho segue a ordem abaixo. O cenário cooperativo de gerenciamento de processos fica para uma atualização posterior.

1. **Estabilidade e persistência (P0).** O labd guarda o trabalho parcial e alterações após a conclusão. A conclusão ainda exige um checkpoint validado. O descarte continua por identidade. Pedidos de reset pendentes ficam registrados nos dois lados e são reconciliados ao reabrir a campanha.
2. **Continuidade pedagógica (P0).** O painel da bancada apresenta a missão, os conceitos, o progresso e o objetivo atual. O NPC compartilha as dicas do painel. O jogo oferece a próxima atividade no CRT após gravar a conquista.
3. **The First Boot.** Prólogo opcional no CRT com cinco entregas verificadas no Linux. Os três perfis de assistência mudam as dicas, e o Penguin Handbook registra os conceitos descobertos.
4. **Terminal UX.** The Forgotten Manual ensina a navegar, pesquisar e sair de `man` e `less`, além de propor um rascunho em Vim. A tecla física ABNT2 e a experiência de um jogador iniciante ainda precisam de playtest.
5. **Integração dos Brains.** Aurora e os painéis de Revisão em Dupla já reagem à mesma validação do labd. Generalizar essa integração para outros equipamentos e dar ao NPC uma sessão PTY própria são passos posteriores.
6. **Living Terminals.** Declarar programas iniciais permitidos no manifesto. Primeiro caso: um arquivo de configuração já aberto no Vim, com instruções e validação pelo estado real.

## Jogar No Penguin Left Behind

O mosaico da Godot reserva áreas para a grade real do shell, as instruções e os atalhos. Em janelas estreitas, a leitura fica abaixo da grade. `Ctrl+Shift+PgUp/PgDn` rola o painel. F1 exibe a próxima dica e, no modo purista, reserva espaço temporário para a leitura. Quando a conquista estiver gravada, `Ctrl+Shift+N` abre a próxima atividade. A troca aguarda um PTY ainda em abertura para liberar a bancada antes de usar a mesma identidade. As bancadas de Edição e Revisão preservam suas identidades e compartilham o estudo da missão. Ao sair do terminal e reabrir o mesmo PTY, os objetivos, as dicas e a posição da leitura continuam disponíveis.

Em `man` e `less`, setas e PgUp/PgDn movem a leitura, `/` e Enter pesquisam, e `q` retorna ao shell. Na tela principal, `Shift+PgUp` percorre o histórico do emulador. A roda encaminha setas ao programa na tela alternativa. A prática em `vi` usa `i`, Esc e `:wq`, com um rascunho na pasta pessoal.

`ContextoPedagogico` combina os objetivos e dicas vindos do labd com textos por idioma e missão no grupo `pedagogia`. Eventos de domínio, validação e progresso ficam ligados às abstrações existentes. Penguin Brain, Equipment Brain, Living Terminals e a missão cooperativa The Station Never Sleeps seguem no roadmap.

## Jogar The First Boot

Em **Novo jogo**, escolha um espaço e um perfil com as setas e Enter. **Filhote** recebe a primeira pista automaticamente e usa F1 para aprofundar. **Explorador** percorre as pistas com F1. **Veterano** recebe uma pista quando pede. O perfil é uma preferência do jogo e pode ser alterado em **Configurações**. Todos usam as mesmas verificações.

Escolha **Começar The First Boot** para treinar no CRT ou **Ir direto para Who Am I?** para se apresentar à equipe de rádio. No CRT, `Ctrl+Shift+B` abre Primeiros Passos. `Ctrl+Shift+N` encerra o treino e segue para a campanha, inclusive antes da conclusão. As cinco entregas cobrem envio de comandos e redirecionamento, navegação, listagem, leitura e criação de arquivos e recuperação de um caminho digitado incorretamente.

`Ctrl+Shift+J` abre ou fecha o **Penguin Handbook**. Use `Ctrl+Shift+PgUp/PgDn` para ler as fichas. Uma etapa validada desbloqueia os conceitos correspondentes no save daquele espaço, com sintaxe, exemplo e explicação em PT ou EN. Pular ou reiniciar o laboratório preserva o aprendizado já descoberto. Saves existentes seguem na missão em que estavam.

O manifesto `first-boot.json` usa um laboratório separado e os checkpoints da campanha. Após um comando, o labd agrupa as verificações assíncronas e devolve o resultado por entrega. Para a etapa em foco, as sondas distinguem arquivo ausente, arquivo criado em `~/treino`, falta de leitura e conteúdo divergente. A validação observa os arquivos entregues e a resposta sobre o erro. O trabalho no shell segue sujeito ao intervalo do checkpoint existente, e o histórico de conceitos não substitui a revalidação do Linux.

## Diagnóstico em Before the Storm

O painel reconhece os backups concluídos e indica, nos objetivos pendentes, o que conferir na cópia dos mapas, no diário, no caminho do farol e nos arquivos originais. Se os mapas originais sumirem e a cópia tiver passado na validação, o painel orienta a restaurá-los a partir de `/srv/backup/mapas`. Se `~/caminho.txt` apontar para o backup, pede a pasta original. Dá para corrigir as duas entregas no mesmo terminal.

As sondas observam o estado que a conta `penguin` consegue ler e rodam em lote. O validador continua conferindo os arquivos e a integridade com as verificações existentes. Observações inconclusivas não geram diagnósticos. A conquista ainda exige o checkpoint validado.

## The First Flight

Os perfis de assistência valem no prólogo e na campanha. Filhote recebe uma pista no painel e aprofunda com F1. Explorador pede pistas progressivas com F1. Veterano recebe uma pista sob demanda. As entregas têm os mesmos critérios em todos os perfis.

O Handbook associa cada objetivo do prólogo e das seis missões principais a fichas em PT/EN. Uma entrega confirmada pelo labd libera as fichas no save. Saves existentes recuperam as fichas das conquistas e das etapas já concluídas do prólogo. A conquista de missão ainda depende da publicação do checkpoint.

The Forgotten Manual explica ausência, leitura, contagem e ordenação dos arquivos de saída. A Home for Everything indica destinos faltando ou inacessíveis, arquivos ainda na origem e temporários restantes. As sondas explicam o resultado da entrega observada.

O painel anuncia o próximo destino após a conquista e mostra o atalho para continuar. Fora do terminal, o CRT indica qual missão vai abrir. O [roteiro de playtest](playtest-first-flight.md) cobre a campanha, teclado ABNT2 e recuperação em uma campanha descartável.

## Traduções e cooperação com Aurora

O seletor de idioma lê `apps/godot/i18n/idiomas.json`. Para adicionar um idioma, registre o código e o nome nesse arquivo e adicione `<código>.json` ao mesmo diretório. Use `en.json` como referência. Os grupos `estacao`, `apresentacao` e `parabens` usam identificadores, `interface` aceita o texto português como chave para mensagens já existentes e `missoes` usa o identificador do manifesto. Preserve os marcadores de formatação, como `%s` e `%d`, e a ordem das listas de objetivos e dicas. Campos ausentes recorrem aos textos-base em português. Os arquivos de instrução dentro do contêiner ainda são mantidos nos manifestos.

Em Revisão em Dupla, a conversa com Aurora permanece aberta durante a leitura. Use `E`, Espaço ou Enter para avançar, as setas para rolar e Esc para fechar. Após a conversa, Aurora procura a frente da bancada, vira para o monitor e pede ao labd que teste a amostra com a conta de serviço `porta`. O painel da Edição informa quando a amostra está em teste ou passou. O painel da Revisão indica se já há uma entrega para executar. O jogador cria a entrega em Edição e grava o relatório em Revisão.

## Checkpoint manual

Feche a campanha antes de executar `labd campanha salvar ID MISSAO` no mesmo Linux ou WSL que executa o labd. Use o campo `campanha` do JSON e o nome da missão no manifesto, como `who-am-i`. Abra a bancada como de costume. Se o laboratório estiver parado, o labd restaura o último checkpoint gravado. Campanhas sem checkpoint mantêm o aviso de recuperação indisponível.

O checkpoint inclui `/home` e `/srv`, com donos numéricos, permissões, ACLs e links. As áreas temporárias, os processos e o estado do terminal ficam fora. O arquivo tem limite de 32 MiB e fica no diretório privado `terminal-heroes-checkpoints` sob `XDG_STATE_HOME` ou `~/.local/state`. A captura usa o contêiner rootless. A restauração extrai os dados dentro de um laboratório novo com as mesmas cotas e a raiz somente leitura.

A publicação substitui o checkpoint anterior após sincronizar os dados. Falha durante a captura mantém o anterior. Um marcador em disco permite repetir a restauração se ela for interrompida com o contêiner parcialmente preenchido. Reset da missão e descarte da campanha removem seus checkpoints. O estado de uma máquina ainda em uso tem prioridade sobre o checkpoint.

## Checkpoint de conclusão

Quando todos os objetivos passam no laboratório da campanha, o labd captura os arquivos de trabalho e valida o conteúdo capturado em outro contêiner rootless com as mesmas restrições. Essa etapa roda separada das sondagens da estação e ocorre uma vez por missão por conexão. O terminal continua disponível e o rádio continua recebendo leituras enquanto a cópia é conferida. A conquista só chega à estação depois que o checkpoint é publicado em disco e só avança o mundo quando o JSON também é gravado.

Se a captura ultrapassar 32 MiB, a cópia não passar ou a gravação falhar, o painel continua exibindo os objetivos verificados e informa que os arquivos não foram guardados. O labd permite nova tentativa após um intervalo curto. Se o processo terminar depois da publicação e antes de gravar o JSON, o checkpoint continua disponível e a próxima validação pode confirmar a conquista. Se a gravação do JSON falhar após um reset do Linux, o aviso continua visível e a reconciliação durável ainda é necessária.

O teste integrado confirma que a conclusão fica bloqueada enquanto o checkpoint ultrapassa o limite, que a retirada do arquivo excedente permite confirmar a conquista e que há um checkpoint publicado quando a resposta de conclusão chega. Os testes anteriores de parada, ACLs, recuperação, isolamento, reset e descarte também continuam rodando.

## Trabalho parcial e resets interrompidos

Teclas e colagens marcam o laboratório para salvamento. Em uma campanha ativa, a primeira alteração arma uma tentativa após seis segundos. O labd captura em segundo plano, apresenta um aviso quando falha e volta a tentar. No retorno ao menu, a Godot solicita encerramento e aguarda o labd, que fecha os PTYs e tenta guardar o trabalho pendente antes de liberar a trava. Fechar a entrada do labd também ativa essa tentativa. A captura de trabalho usa a mesma publicação atômica e abrange edições feitas após a conquista. A última captura publicada é o ponto de recuperação após uma interrupção abrupta. Em editores, grave o arquivo antes de sair. Conteúdo mantido só em memória, processos e o estado do PTY ficam fora.

O save registra o pedido de reset antes de enviar ao labd. O labd marca o laboratório antes de recriá-lo, remove o checkpoint antigo e limpa seu marcador depois de preparar o estado inicial. Se cair entre etapas, a próxima abertura retoma o reset e a estação só encerra a pendência depois que consegue atualizar o JSON. O descarte por identidade remove também marcadores pendentes da campanha correspondente.

`tools/ci/testar_isolamento_saves.py` verifica autosave parcial, recuperação após encerramento abrupto, falha de publicação, alterações após a conquista, ACLs, recuperação de marcador interrompido, isolamento e descarte. Use armazenamento Podman descartável ao rodar fora do CI.

## Verificação da atualização

- Conferidos 51 scripts GDScript, as suítes de estação, menu e frontend, a renderização incremental, o contrato JSON Lines, o conteúdo dos oito manifestos em português e inglês e 22 testes dos importadores de assets.
- Passaram 24 testes CTest, incluindo 11 com Podman rootless, e as 11 verificações de arquitetura. A regressão de saves passou com queda de processo, falha de escrita simulada, restauração, alterações pós-conclusão e descarte.
- O ponta a ponta completo passou no WSL com Godot, labd, Ghostty e Podman rootless. Cobriu Treino, Permission Gate, Revisão em Dupla, rádio, encerramento do labd e processamento da fila de descarte.
- Em laboratório real, `man ls` abriu na tela alternativa, aceitou troca de página e pesquisa, e `q` restaurou a grade principal. Em `vi`, a prática gravou o rascunho e retornou ao shell.
- Ainda faltam um playtest com iniciante absoluto, teclado físico ABNT2 e um teste com reinicialização completa do WSL no Windows. Os testes de recuperação desta etapa pararam o contêiner e interromperam o labd em armazenamento isolado.
