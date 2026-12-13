# The First Flight

Roteiro para observar uma pessoa que nunca usou terminal. Use a mesma revisão para Godot e labd, confirme o Podman rootless e crie uma campanha descartável. Registre o commit, o sistema, o layout do teclado, o idioma e o perfil escolhido.

## Com a pessoa que está jogando

1. Comece num perfil limpo. Peça para criar um jogo, escolher Filhote e encontrar o CRT. Deixe a pessoa decidir onde olhar. Anote se encontra a tarefa atual, as dicas de F1 e o atalho do Handbook sem assistência externa.
2. Durante Primeiros Passos, peça para descrever o que acontece ao digitar um comando, pressionar Enter e ver a resposta. Depois que a primeira ficha abrir, pergunte o que muda com `>` e com `<`. A pessoa deve saber indicar em qual direção os dados vão e que `>` substitui o conteúdo anterior do arquivo.
3. No ABNT2 físico, digite `<`, `>`, `|`, `/` e `~` no shell e confira os caracteres exibidos. Teste um acento e uma tecla que use AltGr. Abra F1, F10, F11, F12 e Ctrl+Shift+J pelo teclado, inclusive em modo purista. Confira se Ctrl+C continua chegando ao shell.
4. Prossiga pelo aviso do próximo destino. Em Who Am I?, confira se a pessoa encontra o recado local. No Manual, observe se consegue abrir `man`, pesquisar, sair com `q`, guardar uma contagem e entender o diagnóstico de lista fora de ordem. No Depósito, observe se distingue criar, mover e apagar. Se copiar as fotos por engano, peça que volte ao painel e tente corrigir.
5. Em Before the Storm, se a pessoa mover os mapas ou registrar o caminho do backup, observe se o diagnóstico permite recuperar a entrega no mesmo terminal. Em The Silent Radio e Permission Gate, confira se percebe a reação da estação e consegue avançar pelo painel ou voltar à exploração com F10.
6. Abra o Handbook depois de uma entrega parcial. A pessoa deve encontrar uma ficha recém-desbloqueada, ler a sintaxe e retornar pelo teclado. Troque para Explorador e Veterano em Configurações e observe a diferença entre a pista inicial, as pistas progressivas e a pista única. Repita a leitura em inglês se o playtest cobre os dois idiomas.

## Observação das seis missões

Antes da primeira tentativa em cada etapa, pergunte “O que você espera que aconteça?”. Depois de uma tentativa incorreta, pergunte “O que você mudaria agora?”. Dê tempo para a pessoa reler o painel e pedir dicas ao parceiro. Registre a primeira intervenção externa e o trecho que gerou dúvida.

| Missão | O que observar |
| --- | --- |
| Who Am I? | Distingue nome e UID e prevê o que acontece ao gravar novamente com `>`. |
| The Forgotten Manual | Consegue voltar do manual e explicar como `<` alimenta a contagem. |
| A Home for Everything | Confere os nomes selecionados pelo asterisco antes de mover ou apagar. |
| Before the Storm | Identifica a pasta original e recupera um arquivo usando a cópia. |
| The Silent Radio | Reconhece uma frequência correta com potência alterada e sabe o que falta reparar. |
| The Permission Gate | Identifica quem pode ler e escrever e corrige acesso excessivo preservando o texto. |

Em uma campanha descartável, reproduza a potência alterada e o acesso de visitante se esses casos não surgirem espontaneamente. Registre separadamente os erros provocados pelo observador. Para cada missão, anote se a pessoa avançou sozinha, com F1, com o Handbook ou com ajuda externa.

## Recuperação com campanhas de teste

1. Durante uma missão, crie um arquivo de teste e valide uma entrega parcial. Confira a lista de fichas, saia pelo menu e continue o mesmo espaço. Verifique o arquivo, as fichas e a fase atual ao retornar. Abra outro espaço e confirme que a descoberta e o arquivo pertencem à campanha anterior.
2. Depois de confirmar a publicação de um checkpoint parcial no ambiente de teste, interrompa o labd dessa campanha e pare apenas seu contêiner descartável. Reabra a campanha, confira o arquivo a partir do shell e observe a revalidação. Registre quanto do trabalho tinha sido gravado antes da interrupção. Alterações feitas após o último checkpoint publicado podem precisar ser refeitas.
3. Repita a abertura com um save anterior a The First Flight. Confirme que o Handbook recupera as fichas das missões já concluídas e das etapas conhecidas do prólogo. Reinicie uma missão do espaço descartável e confira que as fichas continuam disponíveis.

## Registro

Anote o primeiro obstáculo de cada etapa, o que a pessoa esperava que acontecesse, o texto que leu, o que tentou e se conseguiu corrigir o problema sem reiniciar. Registre também o tempo até o primeiro prompt, o tempo entre Enter e o feedback, se a dica ficou visível e se houve intervenção do observador.

Para comparar os casos de redirecionamento, use rascunhos depois da observação. `echo farol > sinal.txt` grava a saída. `wc -l < sinal.txt` lê esse arquivo como entrada e mostra a contagem na tela. `wc -l < sinal.txt > total.txt` usa os dois sinais, lendo de `sinal.txt` e gravando em `total.txt`.
