# Plano narrativo por etapas

> A primeira implementação já está no [Teatro de Bootstead](../teatro.md). O inventário abaixo descreve o ponto de partida do planejamento.

A [bíblia narrativa](biblia-narrativa.md) define a história, o elenco e o currículo. Este plano parte do jogo existente e descreve o que precisa estar jogável antes de expandir a campanha. As etapas abaixo são propostas de trabalho. A primeira entrega é Bootstead com The First Boot.

## Progresso jogável · Dois toques

A etapa 2 já liga o disquete de Kernel e a rotina de Iris à recuperação do rádio. Quem ouviu a história de LUME reconhece a batida da irmã. Quem ouviu Iris relatar outra queda tem apenas o horário e o som. Nenhuma das pistas identifica o emissor. O jogador escolhe um parceiro e guarda a observação no diário. Ver [roteiro do plantão](../teatro.md#dois-toques).

**Who Am I?** mostra quantas entregas o CRT confirmou. Em uma visita ao técnico, a fala reconhece a palavra-código assim que ela é confirmada. A conclusão gravada leva à biblioteca e liga o desaparecimento do endereço de Nix a **The Forgotten Manual**. Em **The Forgotten Manual**, o código e a lista ordenada confirmados exibem o índice junto a Mira. A ficha provisória depende da leitura do laboratório. A ficha arquivada e a revelação sobre a rua de Nix dependem da conclusão salva.

## O que já existe

| Área | Estado conferido no repositório | O que falta para Bootstead |
| --- | --- | --- |
| Mapa e interação | `GeradorMapa` monta Antarctica por semente. A entrada tem CRT e técnico. Há colisões, navegação e objetos interativos. | Dar à entrada uma apresentação de oficina durante o prólogo. Nome, sinalização e posição dos objetos precisam ser legíveis no primeiro minuto. Não é necessário criar um mapa navegável novo para isso. |
| Prólogo e continuidade | Novo jogo oferece o perfil de assistência e a escolha entre The First Boot e Who Am I?. O CRT usa `first-boot` enquanto o treino estiver ativo e incompleto. `Ctrl+Shift+B` permite abrir Primeiros Passos quando disponível no painel e `Ctrl+Shift+N` oferece a saída para a próxima atividade. | Encadear a introdução, a descoberta da falha e o convite à estação, inclusive quando a pessoa pula o treino ou chega a ele pelo CRT. |
| Lab e progresso | `first-boot.json` prepara `~/treino` e valida cinco entregas. `ContextoPedagogico` usa sondas para explicar caminho incorreto, ausência, falta de leitura e conteúdo divergente. `Progresso` registra etapas e descobertas. A conclusão depende de checkpoint e gravação do save. | Associar o resultado da entrega final à reação física. A conclusão de First Boot hoje retorna antes de disparar os eventos de conclusão das missões principais. O novo efeito precisa de um ponto explícito para consumir a validação e reconstruir seu estado. |
| Reatividade | The Silent Radio tem estado consultável, leituras assíncronas e reação visual. `EventosMissao` liga eventos tipados a ações conhecidas da estação. | Reaproveitar o padrão de observação e apresentação para um sinalizador com identidade própria. O rádio e sua missão continuam com suas regras e laboratório. |
| Diálogo e elenco | `CaixaDialogo` fica disponível até avanço ou fechamento, com rolagem pelo teclado. A estação usa `peng-npc` para o técnico e `peng-003` para Aurora. A lógica de amostra, movimento e revisão da Aurora já existe. | Dar a Orin falas contextuais em PT-BR e EN. Introduzir Vera e TUX-01 sem depender de novos sprites animados para a primeira versão. O elenco adicional ainda não foi importado neste recorte. |
| Ensino e acessibilidade | Filhote recebe a primeira pista, Explorador percorre as pistas a pedido e Veterano tem uma pista a pedido. F1, modos acoplado, tela cheia e purista, painel e Handbook funcionam através da Godot. As fichas de `>` e `<` existem no currículo. | Verificar em playtest se a pessoa localiza o CRT, entende erro e redirecionamento, lê cada fala e descobre a atividade seguinte com o teclado e sem intervenção do observador. |

Código e dados conferidos: [estação](../../apps/godot/scripts/mundo/estacao.gd), [gerador](../../apps/godot/scripts/mundo/gerador_mapa.gd), [diálogo](../../apps/godot/scripts/mundo/caixa_dialogo.gd), [Aurora](../../apps/godot/scripts/mundo/aurora_brain.gd), [manifesto do prólogo](../../content/missions/first-boot.json), [contexto pedagógico](../../apps/godot/scripts/mundo/contexto_pedagogico.gd), [progresso](../../apps/godot/scripts/mundo/progresso.gd), [currículo](../../apps/godot/i18n/curriculo.json) e [eventos](../../apps/godot/scripts/mundo/eventos_missao.gd).

## Etapa 1 · Bootstead e The First Boot

O jogador entra na oficina, encontra um CRT e um sinalizador avariado, recupera um boletim e vê o sinal voltar. Chega então a **Who Am I?**, onde se apresenta à equipe da estação. O jogador que escolhe pular continua começando em Who Am I?. Reutilize o fluxo de campanha, o laboratório e a área de entrada existentes para esta primeira entrega.

### 1.1 · Entrada, primeira fala e passagem para a estação

- Apresente a oficina de Bootstead como a abertura do treino. Ligue a interação da entrada à fala de Orin apenas nesse contexto. O técnico atual continua orientando o arco da estação. Reserve `peng-003` para Aurora.
- Dê ao jogador informação suficiente para começar mesmo que abra o CRT antes de falar com Orin. Uma frase de abertura identifica o problema, o comando de prática e como voltar à exploração. Deixe as instruções disponíveis no painel após fechar a fala.
- Introduza Vera numa nota opcional e use uma marca na oficina para sugerir a antiguidade das máquinas. TUX-01 pode aparecer num registro curto apenas se esclarecer o problema. Personagens novos com sprite próprio, rotinas e caminhadas entram na etapa 2.
- Trate a passagem à estação como mudança de contexto da história sobre o fluxo de CRT que já existe. Pular, sair cedo, reabrir Primeiros Passos e continuar um save devem oferecer a atividade apropriada sem pedir diálogos repetidos.

**Pronto quando** um novo jogador consegue começar o treino ou entrar diretamente em Who Am I? pelo teclado, localiza a próxima ação e pode ler as falas sem cronômetro. Um save que já avançou na campanha mantém sua próxima missão.

### 1.2 · Um reparo com consequência no mundo

Use o problema do boletim para ligar a tela ao mapa. As cinco entregas atuais permanecem com o mesmo significado. As falas dão contexto ao trabalho que o verificador já consegue observar.

| Entrega atual | Pergunta que ela responde |
| --- | --- |
| `~/sinal.txt` | Como guardar num arquivo uma resposta que primeiro apareceu na tela? |
| `~/pasta.txt` | Onde estou dentro do sistema de arquivos? |
| `~/lista.txt` | O que existe na pasta que a equipe usa? |
| `~/recado.txt` | O que diz o boletim? |
| `~/recuperado.txt` e `~/motivo.txt` | Como encontrar o arquivo certo depois de um erro e deixar registrada a causa? |

- Use o resultado observado do objetivo de índice `4` de `first-boot`, que confere o boletim e o motivo, para mostrar o estado físico do sinalizador. Antes de uma leitura confiável, mostre **Sem leitura**. Se o laboratório confirmar que a entrega está pendente, mostre **Boletim pendente**. Se confirmar a recuperação, mostre **Sinal restabelecido**. Trate mudanças na entrega, reinício, desconexão e respostas antigas de modo que o equipamento não pareça operacional sem evidência atual.
- Mostre a indicação por cor e texto na interação. Faça a reação breve e idempotente. Uma leitura repetida não repete a fala ou o efeito, e o reparo pode ser percebido sem sair e voltar ao CRT. Ao carregar um jogo, reconstrua o que é observável sem reproduzir uma reação já ocorrida.
- A reação do equipamento acompanha o laboratório. A celebração de conclusão e o avanço histórico aguardam o checkpoint e o save. Se a gravação falhar, mostre que o trabalho passou na verificação e que a conclusão ainda está pendente.
- Oriente quem errou a comparar o nome pedido com a listagem real. Mostre o passo já acertado quando o boletim está correto e falta registrar o motivo. O texto diferencia caminho errado, ausência, leitura negada e conteúdo divergente quando as sondas permitem. Aceite soluções equivalentes no estado final.
- Reaproveite as fichas de redirecionamento. Mostre `>` gravando a saída com aviso de substituição. Ofereça `<` como exemplo consultável que lê de um arquivo. A prática de `<` não acrescenta uma exigência ao manifesto de The First Boot.

**Pronto quando** um estado confirmado no laboratório provoca uma reação perceptível no mundo, a pessoa consegue explicar e corrigir o erro no mesmo terminal, e uma falha de conexão ou de gravação não gera vitória falsa. A estação mantém Aurora, seu rádio e a ordem das seis missões.

### 1.3 · Revisão e playtest do recorte

| Cenário | Evidência para fechar a etapa |
| --- | --- |
| Iniciante absoluto em Filhote | Começa no menu, identifica o próximo passo, abre o CRT, descreve Enter e saída, distingue `>` de `<` com um rascunho e recupera o boletim usando o painel. O observador anota em quais pontos precisou intervir. |
| Explorador, Veterano e tutorial pulado | Os controles levam ao destino esperado. A diferença está no auxílio, e as mesmas entregas são aceitas ou recusadas nos três perfis. Quem pulou entende Who Am I? sem conhecer as falas de Bootstead. |
| Feedback e teclado | PT-BR e EN cabem no painel acoplado, em tela cheia, na janela estreita e no modo purista. A fala pode ser relida. F1, F10, F11, F12, `Ctrl+Shift+J` e avanço de atividade são descobríveis. Teste `<`, `>`, `\|`, `~`, AltGr e uma tecla morta num teclado ABNT2 físico. |
| Estado e recuperação | Teste sem leitura, pendência, recuperação, resultado repetido, recuo e resposta antiga. Feche e reabra uma campanha descartável com trabalho parcial, teste um checkpoint inválido ou falho e confirme que um save antigo continua carregando a missão correta. |
| Regressão | Rode as suítes existentes de menu, estação e mundo, o contrato JSON Lines e os testes de manifesto e CTest com Podman rootless. A sequência principal, o portão, a recaída do rádio e a Revisão em Dupla permanecem jogáveis. Registre a revisão testada e as lacunas do teste manual. |

Use o [roteiro de playtest First Flight](../playtest-first-flight.md), [suíte da estação](../../apps/godot/testes/estacao.gd), [suíte de mundo](../../apps/godot/testes/suites/mundo.gd), [ponta a ponta](../../apps/godot/testes/ponta_a_ponta.gd), [integração dos manifestos](../../libs/labd/tests/integracao_missao.cpp) e [CI de testes](../../.github/workflows/testes.yml). Meça o tempo até o primeiro prompt e entre a solução e o feedback. Compare com a revisão anterior e registre travas encontradas antes de assumir um limite de desempenho.

Divisão sugerida em mudanças pequenas: primeiro apresentação e passagem, depois observação e sinalizador, por fim os ajustes do playtest. Cada mudança futura deve incluir a verificação do comportamento que alterar. O playtest com iniciantes, o ABNT2 físico e a retomada depois de reiniciar o WSL continuam pendentes conforme [The Thinking Station](../thinking-station.md).

## Etapa 2 · Dar vida à oficina e consolidar o arco existente

- Conferir os sprites externos, escolher as atribuições de Orin, Vera e TUX-01 e testar escala, âncora e leitura antes de importar. Fixar a relação entre Bootstead, Phosphor Village e Antarctica quando houver necessidade de uma oficina jogável separada.
- Dar uma rotina cotidiana e um momento de cooperação a cada personagem adicionado. Num diálogo opcional, Orin pode mostrar uma anotação que Vera corrigiu. TUX-01 pode preservá-la e consultar o jogador se duas versões derem instruções diferentes.
- Dar a cada uma das seis missões uma consequência observável coerente com seu laboratório. Começar pelo encadeamento que existe entre nevasca, rádio e portão. Preservar a Revisão em Dupla e usar Aurora como referência para colaboração e autoria entre bancadas.
- Publicar até três achados curtos do Canon of Source, com lenda, nota factual revisada e tradução. Referenciar as fichas atuais do Handbook quando ajudarem a aplicar um conceito.

**Pronto quando** o arco da estação fica compreensível sem material externo e cada reação física pode ser explicada pela missão que a provocou. A oficina deve ter algo para descobrir mesmo depois que o primeiro reparo foi resolvido.

## Etapa 3 · Abrir os arcos avançados um por vez

- Priorizar um incidente delimitado de processos e serviços com PID-1. A Revisão em Dupla fornece referência para duas bancadas no mesmo laboratório. Definir observação, expectativas, limites de recursos e restauração antes de decidir se são necessários novos tipos de laboratório.
- Consolidar as fichas e verificações que cada arco exige antes de abrir mais regiões. Arquivos, fluxos e permissões podem ampliar o que já existe. Rede e servidores exigem uma decisão técnica específica sobre topologia isolada. Kernel, virtualização e arquiteturas alternativas têm dependências próprias no [roadmap](../roadmap.md).
- Entregar capítulos com valor independente. Cada um precisa de problema narrativo, objetivo verificável, consequência no mundo, atividade opcional e documentação recuperável em PT-BR e EN.

**Pronto para avançar quando** cada novo arco abre e fecha um problema local, aceita métodos equivalentes de reparo e demonstra como recuperar um laboratório e um save. A produção avança de acordo com o isolamento e o playtest de cada arco.

## Etapa 4 · Arquivo Negro, Facility 000 e desfechos

Escrever as versões conflitantes do Grande Silêncio, as evidências que conectam Orin e Sudo à Diretoria e a descoberta de TUX-01. Planejar a revelação de THE WATCHDOG como incidente investigável. Condicionar o desfecho a decisões que a campanha consiga mostrar e entregar o epílogo **The Next Boot**, em que o jogador ensina outra pessoa a começar.

## Limites de produção

- A primeira entrega usa o laboratório de `first-boot` e os critérios atuais. Mapas novos, chefes, múltiplos hosts, alterações de backend, QEMU e expansões ficam fora desse recorte.
- O labd valida o estado do Linux por fora da sessão. O Godot interpreta o resultado para ensino e apresentação. Mantenha o shell no contêiner rootless e as mensagens por stdio. Consulte [isolamento](../adr/0005-shell-nunca-no-host.md), [validação](../adr/0006-validacao-por-estado-de-fora.md), [camadas](../adr/0007-arquitetura-hexagonal-e-fitness.md), [stdio](../adr/0009-protocolo-por-stdio.md) e [WSL](../adr/0011-labd-no-wsl.md).
- Identidades de campanha e laboratórios existentes, chaves de conceitos e publicação de checkpoints seguem compatíveis com saves antigos. A apresentação de Bootstead deve se apoiar nos dados de progresso já disponíveis antes de propor campos novos.
- Textos e condições de apresentação ficam separados da lógica técnica. Cada cena deve registrar idioma, contexto, gatilho observável, fala opcional e estado ao reabrir. Reaproveite o catálogo de idiomas, os componentes de diálogo, o painel e as ações existentes. Evite expandir `estacao.gd` com condições específicas de cada fala.
