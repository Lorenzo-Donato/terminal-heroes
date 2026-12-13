# Bíblia narrativa de Terminal Heroes

> A primeira implementação já está no [Teatro de Bootstead](../teatro.md). O inventário abaixo descreve o ponto de partida do planejamento.

Versão inicial de design. Consulte o [plano narrativo por etapas](plano-narrativo.md) para a ordem de produção e o [plano mestre](../plano-mestre.md) para as prioridades técnicas do projeto.

## Premissa

> As máquinas nunca pararam de funcionar. Nós é que esquecemos como falar com elas.

Gerações após o Grande Silêncio, pinguins vivem entre comunidades aquecidas a duras penas e máquinas que ainda executam instruções de uma sociedade desaparecida. O jogador chega à oficina de Orin sem saber interpretar o cursor de um terminal. Anos de trabalho, amizades e reparos depois, sua responsabilidade é preparar outra pessoa para assumir o posto.

O conflito central é quem pode entender, operar e modificar a infraestrutura de que todos dependem. Um reparo importa porque alguém volta a trabalhar, encontra uma lembrança ou consegue falar com a família. Um bom reparo deixa condições para outra pessoa entender o que foi feito e repetir a recuperação.

O tom combina cotidiano acolhedor, humor técnico, melancolia industrial e tensão política. Preserve tempo para refeições, amizades e pequenas rotinas entre as crises. O sofrimento vem das consequências das decisões e das relações entre personagens. O humor pode surgir de um manual pedante, de um serviço antigo cumprindo ordens absurdas ou da literalidade de TUX-01.

## Continuidade com o jogo atual

| Elemento | No jogo hoje | Direção narrativa |
| --- | --- | --- |
| Local inicial | Estação Antarctica, numa ilha gerada por semente, com CRT e técnico na entrada, arquivo, laboratório e sala de servidor. | Bootstead é proposto como um pequeno núcleo de oficinas de Phosphor Village, na rota para a estação. O primeiro recorte reapresenta a entrada existente como oficina em uma abertura curta. A estação continua sendo o destino da campanha. O mapa e a relação geográfica definitiva ficam em aberto. |
| The First Boot | Prólogo opcional no CRT. Quem pula vai para Who Am I?. Cinco entregas em laboratório próprio. | Orin dá contexto às entregas existentes. Um sinalizador local de rota está fora de serviço e volta a responder quando o boletim é recuperado. |
| Elenco | Jogador `peng-000`, técnico da estação `peng-npc` e Aurora `peng-003`. Aurora já tem atividade própria com duas bancadas de jogador e uma bancada de NPC. | Aurora continua no papel de especialista da estação. Orin, Vera e TUX-01 entram por etapas. O técnico mantém a função de orientar a campanha. |
| Boletim e rádio | A palavra `aurora` aparece no treino e a campanha já apresenta um código em Who Am I?. The Silent Radio reflete a configuração do rádio em tempo de jogo. | `aurora` pode ligar o treino à apresentação à estação. O sinalizador da oficina tem função local e identidade própria, distintas das do rádio. |
| Conhecimento | Penguin Handbook em PT-BR e inglês, com fichas por objetivo. | O Canon of Source reúne lendas e documentos históricos encontráveis. A partir desses achados, o Handbook pode explicar fatos e termos quando forem relevantes. |

Referências do estado atual: [campanha e ordem das missões](../../apps/godot/scripts/mundo/campanha.gd), [estação e elenco instanciado](../../apps/godot/scripts/mundo/estacao.gd), [gerador do mapa](../../apps/godot/scripts/mundo/gerador_mapa.gd), [The Thinking Station](../thinking-station.md) e [A Living Station](../a-living-station.md). Phosphor Village aparece na [visão original](project-genesis.md) como vila inicial. The First Boot designa aqui o prólogo existente, com instrução de terminal para iniciantes. O estudo de bootloader e recuperação de inicialização daquela visão cabe no arco posterior de arquitetura.

## Linha do tempo interna

1. **Casa dos Sinos.** Pesquisadores deixam o projeto MULTICS e constroem máquinas e ferramentas menores. O trabalho produz uma tradição de caminhos, interfaces, manuais e ferramentas que se combinam.
2. **Cisma das licenças.** À medida que o acesso ao código e a capacidade de reparar programas se restringem, o movimento GNU do Gnu defende as quatro liberdades. A Catedral Inacabada guarda a pesquisa de uma arquitetura alternativa.
3. **Helsinkernel e Grande União.** O kernel experimental de Penguinus ganha colaboradores. Seu trabalho e o de comunidades que mantêm ferramentas GNU acabam reunidos em sistemas usados por muitos povos. A lenda pinta um encontro entre os dois fundadores. As fontes reais e ficcionais devem identificar esse encontro como símbolo.
4. **Diretoria da Conveniência.** A administração de aquecimento, transporte, incubadoras e comunicações se concentra. O sistema THE WATCHDOG aplica as regras da Diretoria. Equipes locais perdem acesso, pessoal e documentação.
5. **Grande Silêncio.** Serviços críticos caem em cadeia. Certificados vencidos, versões incompatíveis, alertas suprimidos, backups sem teste e falta de autonomia local complicam a recuperação. Cada comunidade lembra uma causa diferente.
6. **Longo Inverno.** Algumas estações sobrevivem com procedimentos transmitidos oralmente. Grupos reorganizam a manutenção e disputam o acesso a registros, peças e credenciais. Regulus conquista apoio ao restabelecer serviços e converte a autoridade local em poder político.
7. **Campanha.** O treino resolve um problema pequeno que alguém consegue ver da janela. A estação permite que o jogador teste essa mesma capacidade sob pressão. Mais tarde, o Arquivo Negro liga o passado de Orin e Sudo às decisões da Diretoria. Facility 000 permite reconstituir a cascata e manter serviços em operação enquanto a infraestrutura antiga é aposentada.

## As Três Fundações

| Tradição | Lenda e personagens | O que o jogador aprende |
| --- | --- | --- |
| Unix · Casa dos Sinos | Kennard Thomson e a Árvore Sagrada, Dennis Ritchfeather e a Linguagem da Criação, Douglas McFlipper e os Fluxos Conectados, Brian Kernighorn e os Manuais Sagrados. | Árvores de diretórios, descritores, fluxos e ferramentas pequenas, C, portabilidade, manuais e interfaces. Os habitantes debatem onde essas escolhas ajudam e onde complicam a manutenção. |
| GNU · O Gnu | Richard Stallgnu, as Quatro Liberdades numeradas de zero a três, o Pacto do Copyleft e a Catedral Inacabada. | Liberdade de executar, estudar e mudar, redistribuir e distribuir versões modificadas. O acesso ao código é necessário para estudar e modificar. Fichas posteriores explicam copyleft, GPL, ferramentas GNU, Hurd e o acrônimo recursivo. |
| Linux · Penguinus | Penguinus Torvalds escreve um kernel experimental em Helsinkernel. Cartas e contribuições preservadas devolvem autoria à comunidade. | Kernel e espaço de usuário, chamadas de sistema, drivers, escalonamento, memória, distribuições e os debates de arquitetura em torno de MINIX e Linux. |

A Grande União pode aparecer como gravura, procissão ou cena simbólica. As fichas factuais distinguem a linhagem Unix, BSD e sistemas do tipo Unix, GNU como projeto de software livre, Linux como kernel, distribuições GNU/Linux e sistemas baseados em Linux com outro espaço de usuário. POSIX entra como padronização de interfaces. As Ilhas Berkeley têm história própria.

Cada registro que mistura os dois planos deve marcar **Lenda de Antarctica** e **História da computação**, com equivalentes em inglês. Personagens podem defender mitos conflitantes. A documentação pedagógica e os registros factuais precisam de revisão técnica, fontes históricas e exemplos verificáveis antes de publicação.

## O mistério de THE WATCHDOG

No início, o público conhece apagões, rotas automatizadas que atendem destinos vazios e relatos sobre uma inteligência hostil. Em seguida, descobre registros retirados de circulação e procedimentos cuja execução ninguém mais pode autorizar. Os commits do Arquivo Negro ligam Orin e Sudo a decisões concretas. As versões dos dois são incompletas por vergonha, lealdade e pelo que cada um conseguiu observar.

Em Facility 000, serviços, agendadores, monitoramento e controle de acesso explicam o comportamento que parecia sobrenatural. A narrativa deve permitir reconstruir a cascata com evidências de horários, dependências e decisões registradas. A prova final é manter a cidade atendida durante a migração, preservar dados, demonstrar restauração e deixar procedimentos que sucessores consigam usar. TUX-01 traz uma pergunta pessoal para esse conflito. Seus criadores trataram como defeito a capacidade de pedir esclarecimentos diante de ordens incompatíveis.

## Facções

| Facção | O que protege | Conflito jogável |
| --- | --- | --- |
| Custódios | Continuidade dos serviços e segurança operacional. | Manter uma clínica funcionando enquanto se devolve acesso à equipe local. Há oficiais dispostos a rever procedimentos quando a equipe demonstra capacidade de recuperação. |
| Rootless | Autonomia técnica e educação pública. | Uma intervenção independente pode salvar uma comunidade e deixar dependências sem dono ou documentação. |
| Guardiões do Manual | Memória, autoria, código e documentação. | Uma cópia de preservação pode disputar espaço com uma necessidade urgente. Documentos também podem expor pessoas. |
| Daemon Eterno | Serviços antigos que sustentaram comunidades por gerações. | Migrar um serviço venerado preservando a função e os registros que lhe dão significado. Há seguidores abertos a testar a migração. |
| Mercado Null | Circulação de peças, programas e informação. | Uma peça útil pode ter procedência duvidosa. Socket prefere falar de quem fará a manutenção depois da venda. |
| Reino de Root | Autoridade central sob Regulus, legitimada por reparos reais. | Uma conta com privilégios locais tem limites em outros sistemas. O jogador precisa negociar acesso e responsabilidade entre quem realmente mantém cada serviço. |

## Elenco e relações

| Personagem | Desejo, tensão e função | Vínculos |
| --- | --- | --- |
| Orin | Quer que todo vizinho possa aprender a manter a oficina. Paciente com iniciantes, evita falar de sua participação no WATCHDOG. Guarda os nomes de seus alunos em arquivos pessoais. | Pai adotivo de Vera. Partilha responsabilidade com Sudo. A relação com o jogador passa de tutoria a respeito entre colegas. A perda de memória e a possível herança da oficina ficam para o arco tardio. |
| Vera | Gosta de tornar um reparo possível com o que tem à mão. A pressa a faz adiar testes e documentação. | Ama Orin e se irrita com seus silêncios. Rivaliza com PID-1 sobre urgência e trabalho sustentável. Pode desenvolver amizade ou romance em arcos posteriores. |
| TUX-01 | Quer saber quais lembranças são suas. Leva instruções ao pé da letra e repete perguntas que os antigos operadores mandaram ignorar. | Orin começa tratando-o como equipamento. A relação muda quando o droid aponta uma contradição que todos tinham aceitado. |
| Aurora | Especialista em antenas que confia em amostras, revisão e evidência de autoria. | Dupla profissional do jogador em Revisão em Dupla. Sua prática de revisar antes de instalar pode contrastar com a pressa de Vera num arco posterior. |
| Comandante Sudo | Protege instalações críticas e muda de posição quando alguém demonstra julgamento e recuperação confiável. | Irmão mais velho de Mira. Seu histórico com Orin informa sua cautela e seus atos de omissão. |
| Mira | Quer preservar as histórias que somem quando só se copiam dados operacionais. | Discute com Atlas sobre a venda de artefatos e com Sudo sobre acesso aos arquivos. Backups, checksums e Git têm impacto no que consegue devolver às famílias. |
| PID-1 | Mantém serviços demais e raramente descansa. Deseja poder se ausentar sem que tudo pare. | A rivalidade com Vera pode virar colaboração quando a automação que ela propõe inclui testes, alertas e instruções. |
| Regulus | Acredita que seu controle mantém a população viva. Teme que dividir autoridade repita o colapso. | Precisa de equipes com conhecimento e acessos que a Coroa não consegue substituir. Sua capacidade real de restaurar serviços ajuda a explicar sua popularidade. |

O elenco de apoio tem função própria. Atlas investiga instalações antigas. Nix cresce até poder assumir um reparo sem supervisão. Pax conhece famílias e rotas esquecidas, enquanto Iris conhece os limites da rede reconstruída. Clank lida com hardware e seus sinais físicos. Professor Segwick pesquisa arquiteturas alternativas. Moby Dock e Captain Kube ficam para expansões.

Em cada arco, dê aos personagens pelo menos um interesse fora do trabalho e uma relação que possa ser vista sem a presença do jogador. A primeira oficina pode mostrar chá guardado para outra pessoa, uma lista de turnos rasurada ou um conserto improvisado com a anotação de quem virá depois. Atribuições propostas no material de visão, como `peng-elder`, `peng-hacker` e `peng-droid`, aguardam conferência e importação. O repositório tem cinco spritesheets de personagem e a escala de produção deve partir delas. Veja a [auditoria de sprites](../assets/auditoria-sprites.md) e o [inventário utilizado pela Godot](../../apps/godot/assets/personagens).

## Abertura jogável em Bootstead

**Situação.** A neve cobre as marcas da rota até Antarctica. A equipe precisa de um sinalizador local para indicar que o boletim de rota está legível. A luz e uma inspeção textual mostram a condição do sinal. O CRT está a poucos passos da entrada. Orin orienta da bancada, Vera tem uma hipótese sobre o boletim e TUX-01 só ganha uma fala quando puder contribuir com a investigação.

| Cena | Ação e descoberta |
| --- | --- |
| Chegada à oficina | Em exploração, o jogador pode inspecionar o sinalizador e conversar com Orin. Um recado breve também acompanha a interação direta com o CRT. Uma marca da Árvore gravada na bancada sugere que a oficina é mais antiga que seus ocupantes. Quem escolhe pular chega a Who Am I? pelo fluxo atual. |
| Primeiro prompt | Orin explica que o terminal exibe a interação e que o shell interpreta o comando. O jogador envia `echo farol`, lê a saída e aprende a guardá-la em um arquivo. O painel continua acessível quando a fala fecha. |
| O caminho do boletim | O jogador usa `cd`, `pwd`, `ls` e `cat` para se orientar. Vera descobre que a referência que anotou tem uma letra a menos. O arquivo verdadeiro está no mesmo laboratório e pode ser encontrado por listagem. |
| Recuperação | O jogador lê o erro, localiza o boletim e entrega a cópia e o motivo já previstos no manifesto. Quando o estado real confirma ambos, o sinalizador responde com luz e texto. Uma fala curta reconhece a recuperação. |
| Apresentação à estação | A oficina tem um boletim válido e a campanha confirma o treino após a gravação. O painel indica Who Am I? e permite continuar pelo teclado. Quem pulou recebe em Who Am I? o recado necessário para se identificar. |

### Amostra de falas

| Momento | PT-BR | EN |
| --- | --- | --- |
| Orin, ao abrir o CRT | “Digite `echo farol` e aperte Enter. O shell interpreta o comando. A resposta aparece aqui no terminal.” | “Type `echo farol` and press Enter. The shell interprets the command. The output appears here in the terminal.” |
| Vera, ao investigar o caminho | “Anotei o nome de memória. Liste a pasta e compare com o erro. O boletim pode estar ali.” | “I wrote the name from memory. List the directory and compare it with the error. The bulletin may still be there.” |
| TUX-01, em conversa opcional | “O arquivo solicitado está ausente. Gostaria de comparar a solicitação com o que existe?” | “The requested file is missing. Would you like to compare the request with what exists?” |
| Orin, após confirmação | “O sinal voltou. Deixe o motivo do erro junto do boletim. Quem pegar o próximo turno vai precisar dele.” | “The signal is back. Leave the cause of the error with the bulletin. Whoever takes the next shift will need it.” |

A fala de Vera pertence à orientação sobre o caminho. Ela pode ser lida sem que o jogo precise deduzir qual comando a pessoa digitou. Se a pessoa chegar à entrega por outro método, a reação reconhece o diagnóstico entregue e a recuperação observada. As falas permanecem visíveis enquanto a pessoa lê e oferecem avanço e fechamento pelo teclado. O sinalizador comunica o estado também por texto, e o efeito de reparo não toma o foco do shell.

## Campanha e currículo

### O arco da estação que já existe

| Atividade | O que se aprende no laboratório | Papel na história |
| --- | --- | --- |
| The First Boot | Entrada, saída, `>`, navegação, leitura, escrita e recuperação de caminho. `<` já tem ficha no Handbook. | O boletim deve ficar utilizável para o próximo turno da oficina. |
| Who Am I? | Leitura do recado, redirecionamento, `whoami`, `id` e UID. | A equipe da estação pode identificar quem está usando o terminal. |
| The Forgotten Manual | `man`, ajuda, arquivos ocultos, `wc` e `sort`, com prática de leitura no terminal. | Um arquivo de manutenção só volta a ser útil quando a equipe sabe localizar e interpretar suas anotações. |
| A Home for Everything | Diretórios, `mkdir`, `mv`, `rm` e padrões. | O depósito volta a separar fotos, notas e arquivos temporários. |
| Before the Storm | `cp`, cópia recursiva, caminhos absolutos e recuperação de originais. | A estação se prepara para perder acesso aos registros durante a tempestade. |
| The Silent Radio | `grep`, contagem, pipes, edição e integridade da configuração. | O jogador restaura a comunicação, e a estação acusa uma nova falha se a configuração mudar. |
| The Permission Gate | Identidades, grupos, permissões, ACLs e acesso efetivo. | O controlador volta a abrir a porta sem conceder acesso indiscriminado. |
| Revisão em Dupla · opcional | Duas identidades Linux no mesmo laboratório, scripts, amostras e autoria. | Aurora orienta a validar uma entrega produzida em outra bancada. |

### Arcos futuros

Os capítulos agrupam temas e lugares. A produção deve integrar o arco da estação a essa estrutura antes de aprovar novas missões que cubram os mesmos objetivos.

| Capítulo | Lugar e conflito | Aprendizado |
| --- | --- | --- |
| I · Everything Is a File | Fileworks e a Árvore Sagrada. Encontrar registros úteis sob uma hierarquia antiga. | Arquivos, caminhos, links e organização. |
| II · The Gospel of Streams | Casa dos Sinos. Reconstruir um relato a partir de saídas diferentes. | Entrada, saída e erro padrão, redirecionamento, pipes e filtros. |
| III · The Broken Machine | Uma oficina industrial com Clank e TUX-01. Descobrir qual componente deixou de responder. | CPU, memória, armazenamento, firmware e drivers. |
| IV · Permission Denied | Território custódio. Devolver a manutenção a quem precisa fazer o trabalho. | Contas, grupos, autenticação, autorização e privilégio mínimo. |
| V · The Forbidden Manuscript | Recuperar textos GNU e versões divergentes da Grande União. | Licenças, código-fonte, copyleft e sistemas Unix-like. |
| VI · The Daemons Never Sleep | Cidade dos Daemons. Entender os turnos de PID-1 e por que um serviço cai. | Processos, sinais, logs, serviços e agendamento. |
| VII · Children of the Shell | Vera e PID-1 automatizam rotinas que a equipe precisa conseguir manter. | Bash, variáveis, funções, códigos de saída e tratamento de erros. |
| VIII · The Nameless Host | Comunidades isoladas voltam a localizar umas às outras. | Interfaces, endereços, DNS, rotas, portas e protocolos. |
| IX · The Last Message | Pax e Iris tentam entregar mensagens antigas e reunir uma família. | SSH, chaves, TLS, SMTP e filas de entrega. |
| X · The Tower of Babel | Serviços públicos de um distrito dependem uns dos outros. | HTTP, proxies, aplicações e diagnóstico de dependências. |
| XI · Read-Only Memories | Arquivo Negro. Mira e Atlas recuperam o histórico que envolve Orin. | Arquivos, checksums, Git, backups e restauração. |
| XII · The Cathedral of the Kernel | Laboratórios antigos, Segwick e a Catedral Inacabada. | Chamadas de sistema, memória virtual, interrupções, virtualização e arquiteturas de kernel. |
| XIII · The Last Superuser | Regulus encontra os limites da autoridade da Coroa. | Fronteiras de acesso, autorização distribuída e resposta a incidentes. |
| XIV · Kernel Panic | Facility 000. Migrar o legado e manter os bairros atendidos. | Dependências, documentação, recuperação testada e migração segura. |
| Epílogo · The Next Boot | A oficina recebe alguém que nunca usou um terminal. | O jogador ensina uma primeira tentativa e entrega procedimentos que outras pessoas podem manter. |

## Descobertas, encontros e desfechos

- **Canon of Source.** Primeiras peças propostas: uma gravura da Árvore, uma cópia marginal do Pacto GNU e uma carta de Penguinus com notas de outros colaboradores. Podem aparecer em placa, arquivo opcional ou correspondência. Cada peça posterior pode juntar lenda, contexto factual e descoberta prática. Os livros de Fluxos, Processos, Sinais, Acesso, Serviços, Armazenamento, Restauração e Kernel seguem os capítulos que dão contexto à leitura.
- **Vida comum e missões opcionais.** Reenviar uma mensagem de Pax, identificar fotos resgatadas por Mira e deixar manutenção documentada para que PID-1 tire férias. Use cafés, bibliotecas e oficinas para mostrar por que as pessoas querem que os sistemas voltem. Pequenos segredos como uma casa `.home`, a Casa de Chá 418 e um pato de depuração podem recompensar curiosidade e apresentar seus conceitos pelo contexto.
- **Encontros técnicos futuros.** Processos fora de controle, falta de espaço, erros de autorização e dependências que falham em cadeia são problemas observáveis. Mostre o que a recuperação precisa preservar. O resultado deve ser verificável em laboratório isolado, com limites e recuperação definidos antes da produção do encontro.
- **The Next Boot e outros finais.** *Order Restored* mantém o serviço estável sob administração central. *The Age of Freedom* devolve autonomia e cria trabalho de coordenação. *The Machine Preserved* conserva sistemas antigos e a manutenção que exigem. *The Next Boot* depende de documentação, recuperação demonstrada e comunidades capazes de assumir o trabalho. As consequências decorrem das decisões e dos sistemas deixados para trás, sem medidor de moralidade.

## Regras de escrita e revisão

Antes de ensinar um conceito, dê ao jogador uma razão para usá-lo. Apresente um exemplo concreto, ofereça assistência graduada, reconheça o que já funcionou e deixe tentar outra vez. Em rascunhos descartáveis, `echo farol > sinal.txt` grava a saída em `sinal.txt` e substitui seu conteúdo anterior. `wc -l < sinal.txt` lê o arquivo como entrada e mostra a contagem na tela. O primeiro deve ter uso guiado no prólogo. O segundo pode ficar como demonstração opcional até ganhar aplicação no Manual.

Registre textos PT-BR e EN por cena, estado, personagem e chave estável. Comandos e caminhos ensaiados permanecem iguais nos dois idiomas quando pertencem ao mesmo manifesto. Relações, diálogos opcionais e escolhas políticas podem mudar o acesso a cenas, mas todos os perfis e caminhos narrativos precisam de acesso equivalente ao ensino e à validação. Falhas do laboratório pedem diagnóstico e recuperação. O jogador deve ter tempo para ler tanto a fala de um personagem quanto a saída que a motivou.
