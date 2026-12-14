# Teatro de Bootstead

Em **Novo jogo**, escolha **The First Boot** para abrir a oficina de Bootstead com Orin e Kernel. Quem vai direto a **Who Am I?** encontra a mesma estação, os personagens e a trama da carta. A abertura usa a entrada da estação Antarctica gerada por semente. Bootstead ainda não tem mapa separado.

## Jogar

- Escolha **English** ou **Português** no menu principal. A preferência também fica nas configurações. O idioma afeta as falas, os nomes apresentados na interface, objetivos, exemplos e dicas. As contas, variáveis do shell, caminhos reais e nomes de arquivos seguem o contrato do laboratório. O manifesto novo de Who Am I? deixa as instruções no painel. Laboratórios restaurados de um checkpoint antigo podem conservar o aviso bilíngue em `~/.bash_aliases`.
- Use **E** perto de um pinguim. **E** ou **Enter** avança, **↑/↓** rola a leitura, **←/→** escolhe e **Esc** fecha sem confirmar a escolha. **F12** pausa. Os atalhos de função no terminal respeitam o perfil de teclado.
- As cenas de conclusão entram quando você volta à exploração ou segue para outra atividade. A transição com **Ctrl+Shift+N** retoma o próximo terminal depois das falas. Em The First Boot, o indicador do farol acompanha o quinto objetivo. Uma leitura incerta invalida a indicação e a reação pendente.
- Fale com **Vera** na entrada e escolha **Mira** ou **Pax**. O marcador acompanha a etapa. Procure **Nix** no arquivo e consulte o registro da entrega no Handbook com **Ctrl+Shift+J**. Os corações contam contribuições únicas registradas por personagem. Repetir uma fala não acumula pontos.
- **TUX-01** oferece três conversas curtas sobre computador, Linux e servidores. **Iris** dá acesso às bancadas de edição e revisão no laboratório da Aurora. As duas contas compartilham os arquivos da missão Revisão em Dupla. A entrega da carta e a validação da dupla desbloqueiam uma decisão sobre a chave do repetidor, em qualquer ordem.
- A escolha após The Silent Radio muda a conversa sobre a ordem de evacuação. As chaves e os vínculos pertencem à história. A permissão efetiva que abre o servidor continua validada pelo Linux.

## Implementação e limites

O [roteiro](../apps/godot/scripts/mundo/roteiro.gd) associa sequências a personagens e chaves dos catálogos [PT](../apps/godot/i18n/pt.json) e [EN](../apps/godot/i18n/en.json). As falas incluem encontros de uma página, aulas opcionais e cenas com vários locutores. Os sprites usam rotação, caminhada, retrato e sinais de expressão. O jogo usa sinais sonoros curtos para ações e mudanças de estado. A opção de som nas configurações controla esses efeitos.

O [Teatro](../apps/godot/scripts/mundo/teatro.gd) entra pelo menu da campanha e usa o roteador de entrada da estação. Ele recebe a validação filtrada por bancada, acompanha Aurora e os eventos de rádio e adia diálogos até a exploração. O sinal `evento(tipo, origem, valor)` comunica as transições. As bancadas trocam trabalho pelo laboratório de Revisão em Dupla. A ligação com outros computadores usa o diário e as mensagens do painel. O prólogo e as seis missões continuam em laboratórios isolados.

O campo opcional `historia` do save guarda uma contribuição por cena. O carregamento de saves antigos marca como passadas as cenas das missões já concluídas. A gravação de uma escolha usa a publicação existente do save e precede os efeitos. Reiniciar o laboratório preserva as lembranças adquiridas. O estado operacional do rádio e do farol depende de leituras atuais.

## Verificação

Depois de importar os recursos, rode `godot --headless --path apps/godot --script res://testes/teatro.gd`. A suíte cria saves temporários, injeta respostas determinísticas e percorre as duas rotas, o fluxo de câmera, o painel, as reações do rádio, a integração com Aurora e as escolhas de encerramento. O CTest cobre a semântica dos manifestos no Linux. Para a parte manual, use o [roteiro de playtest](playtest-first-flight.md) e verifique também se o jogador consegue localizar Vera, distinguir o destino da carta do objetivo no CRT e retomar a campanha após uma conversa.

## Rota dos Sinais

Depois de abrir o portão em **Permission Gate**, use **G** durante a exploração. A viagem segue Antarctica → Oficina do Norte → Ilha do Repetidor → Antarctica. **E** abre cada computador. **F10** devolve o controle ao jogador sem encerrar o shell. Se houver quatro terminais abertos, use `exit` em um ocioso antes de iniciar outro.

Clank recebe o jogador na oficina. O número amarelo no monitor indica que a porta foi configurada. **!** indica configuração incorreta, **RX** indica recibo válido com a porta correta e **?** indica leitura desconhecida. São dados da última validação do laboratório. O encerramento de um processo não apaga recibos nem conquistas.

As ilhas são geradas na primeira visita pelas sementes 53 e 119. A câmera muda de limites sob uma cortina opaca. A estação permanece carregada. Ao reabrir o jogo, o jogador volta à base e pode viajar outra vez. Os checkpoints preservam arquivos, sem retomar processos em execução.

No playtest, confira o desembarque com som ligado e desligado, a troca de ilha sem fechar o primeiro shell e a resposta de Clank após a [troca TCP](../content/missions/README.md#rota-dos-sinais). Altere uma porta depois do sucesso e confira que o indicador muda sem perder a conquista.

## Kernel · The Last Maintainer

A oficina ocupa a entrada de Bootstead, junto ao CRT. Em **Novo jogo → The First Boot**, Orin apresenta o problema e Kernel propõe um turno em dupla. As setas escolhem entre abrir o CRT e explorar. **E** perto de Kernel permite ler um disquete, voltar ao prólogo ou tomar chá. A rotina de bancada pausa durante o diálogo e quando o jogador se aproxima.

### Roteiro curto de playtest

1. Compare Filhote, Explorador e Veterano. Os dois primeiros recebem analogias do mentor para o próximo objetivo pendente. Filhote também recebe a dica automática. Use F1 para a ajuda do perfil. As regras Linux são as mesmas.
2. Complete a recuperação do boletim e identifique o arquivo ausente. Use F10 para observar a luz âmbar. Altere o motivo e valide novamente. A luz deve apagar sem desfazer a história. Ao perder a sessão, a leitura volta a desconhecida.
3. No prólogo, leia `cat /srv/kernel.log`. Grave o valor de CALL em `~/turno.txt` com uma quebra de linha. O chamado aparece no CRT e a cena aguarda a saída do terminal. Volte a Kernel, tome chá, abra o diário com Ctrl+Shift+J e recarregue o save. A caneca e o disquete devem ser lembrados uma vez. Depois da cena da Rota dos Sinais, volte para a conversa sobre as portas.

O manifesto mantém cinco objetivos. A sonda extra verifica o conteúdo da resposta, sem exigir um comando específico ou provar que o arquivo foi lido. O registro é ficcional. Nenhum processo persistente ou acesso de rede foi adicionado. Em checkpoints anteriores sem o arquivo, a sonda de leitura habilita a pista do rótulo após uma validação. Recompile o labd para carregar o manifesto. A memória usa os IDs de cena no save existente e não substitui a validação atual.


## Dois toques

1. Conclua a conversa sobre LUME ou acompanhe com Iris o retorno e a nova queda do rádio. O diário passa a convidar para o plantão. A primeira rota dispensa provocar uma falha.
2. Com o rádio operacional, visite Kernel com **E**. Após uma falha, a primeira leitura nominal indica recuperação. A segunda confirma o sinal. A batida às 03:17 é ficcional.
3. Escolha Kernel ou Iris com as setas. O plantão fica registrado em `historia.escuta`. Cancelar antes da escolha permite tentar de novo. Se interromper a resposta, procure Kernel para retomá-la, mesmo sem sinal. A lembrança não restaura o equipamento.
4. No prólogo, cancele a conversa automática do disquete e repita a validação. O diálogo continua fechado. **E** em Kernel recupera a conversa enquanto a chamada estiver confirmada.

## Ensaios de caos

Depois de importar o projeto, rode na raiz `python3 tools/ci/caos.py ./godot`. Passe as sementes depois do executável para reproduzir, por exemplo `python3 tools/ci/caos.py ./godot 17`. O CI usa seis sementes em pares de processos. Cada processo usa 60 Hz, som desligado e save temporário próprio. A falha mostra a semente, o passo e as oito ações mais recentes.

- **Esbarrão** começa com um pixel de sobreposição e corre por 60 quadros contra um morador. O corpo em repouso mantém a posição e ainda aceita movimento intencional.
- **Ruído** repete uma validação após cancelar o diálogo e injeta uma sonda inválida.
- **Passeio** intercala 240 ações entre visitas, escolhas, cancelamentos, degradação da portadora, reparos e desconexões. Verifica foco, recompensas, fila e memória relida do disco. A aproximação nas visitas é por reposicionamento. O ensaio de contato usa a física real.

Os ensaios injetam observações na fronteira do jogo. A integração Linux continua coberta pelos testes do labd. A semente 17 reproduziu deslocamento e retomada indevida de diálogo antes das correções.

## Revisão estrutural

Rode `python3 tools/ci/acoplamento.py` para ver Ce (outras classes referenciadas) e Ca (classes que referenciam esta). A aproximação conta nomes globais nos scripts de produção. Ignora comentários, strings e atributos, sem resolver chamadas dinâmicas, sinais ou dependências de cenas. O CI limita Ce e bloqueia novos pares de referências recíprocas. Ciclos indiretos continuam fora dessa verificação.

| Indicador | Antes | Depois |
|---|---:|---:|
| Estacao · Ce / Ca | 33 / 4 | 25 / 4 |
| Teatro · Ce / Ca | 16 / 3 | 16 / 2 |
| Configuracoes · Ce / Ca | 6 / 22 | 6 / 3 |
| Pares recíprocos diretos | 12 | 5 |
| Complexidade de Estacao._ao_validar | 14 | 5 |
| Complexidade de Teatro.avancar | 15 | 10 |

O ciclo de vida das bancadas foi extraído de `Estacao` para `GestorBancadas` (`Ce = 9`, sem ciclos), a leitura de idioma/traduções migrou para `CatalogoIdiomas` (`Ce = 0`, reduzindo `Configuracoes` de 22 para 3 consumidores diretos e eliminando 4 ciclos diretos), e a apresentação/métricas da grade saíram de `TerminalVivo` para `RenderTerminal` (`Ce = 5`, sem ciclos). Ao tocar nessas áreas, priorizar a redução de acessos globais. As escolhas de personagem compartilham um catálogo entre diálogo e carregamento do save para evitar divergências de nomes e ordem.

## Estação Linux · O mapa é uma árvore

Na exploração de Bootstead, pressione **L** para viajar ou voltar. O passeio está disponível desde o início, inclusive para quem pulou o prólogo. Siga as setas, investigue com **E** ou espaço e use **F1** para rever a introdução. **Esc** fecha a leitura. As doze pistas são opcionais e podem ser interrompidas. A posição e o número da pista duram até fechar a campanha.

O corredor central representa a raiz `/`. A sala que contém outra pasta tem uma porta para ela. A porta restrita de `/root` fica no lado sul do corredor. Examine-a pelo lado de fora. Os nomes de diretórios mantêm a grafia do Linux em ambos os idiomas. Os atalhos de distribuições com usrmerge são explicados nas salas correspondentes. O mapa representa caminhos lógicos e não segue links simbólicos.

### Playtest com um iniciante

1. Comece em `/home/penguin`. Atravesse a porta para `/home` e aperte **E**. Pergunte qual porta corresponde a `cd ..` e o que aconteceria se tentasse subir além de `/`.
2. Visite `/tmp`, `/dev` e `/tmp` novamente. O rascunho permanece porque o funil recebeu apenas uma cópia. Saia com **L** e volte para simular a limpeza. Confira o contador em `/run` e as cinco últimas passagens em `/var/log`. Esses exemplos são locais ao mapa.
3. Pressione **T** para abrir o shell do Atlas. O teclado passa a escrever no terminal. Digite uma linha por vez e pressione Enter. `pwd` mostra onde o shell está. Andar pelo cenário não executa comandos. Em teclado com tecla morta, use til e espaço para digitar `~` ou escreva `/home/penguin` por extenso.
4. Confira as quatro placas com **F10**. Interrogação indica ausência de leitura, círculo indica endereço pendente e marca verde indica endereço confirmado. Troque um endereço e confirme que só a placa correspondente muda. Refaça o passo sem reiniciar. Verifique o Handbook e o save depois de sair e voltar.
5. Teste em inglês e português. Confira a volta ao ponto inicial, a câmera, a pausa, a troca de terminal e a independência das seis missões principais.

Após importar os recursos, execute `godot --headless --path apps/godot --script res://testes/estacao_linux.gd`. O teste verifica a conectividade, percorre o guia por células, envia eventos de teclado e injeta validações. O teste C++ separado usa o Linux real.
