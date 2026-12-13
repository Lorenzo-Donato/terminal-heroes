# Teatro de Bootstead

Em **Novo jogo**, escolha **The First Boot** para abrir a oficina de Orin. Quem vai direto a **Who Am I?** encontra a mesma estação, os personagens e a trama da carta. A abertura usa a entrada da estação Antarctica gerada por semente. Bootstead ainda não tem mapa separado.

## Jogar

- Escolha **English** ou **Português** no menu principal. A preferência também fica nas configurações. O idioma afeta as falas, os nomes apresentados na interface, objetivos, exemplos e dicas. As contas, variáveis do shell, caminhos reais e nomes de arquivos seguem o contrato do laboratório. O manifesto novo de Who Am I? deixa as instruções no painel. Laboratórios restaurados de um checkpoint antigo podem conservar o aviso bilíngue em `~/.bash_aliases`.
- Use **E** perto de um pinguim. **E** ou **Enter** avança, **↑/↓** rola a leitura, **←/→** escolhe e **Esc** fecha sem confirmar a escolha. **F12** pausa. Os atalhos de função no terminal respeitam o perfil de teclado.
- As cenas de conclusão entram quando você volta à exploração ou segue para outra atividade. A transição com **Ctrl+Shift+N** retoma o próximo terminal depois das falas. Em The First Boot, o indicador do farol acompanha o quinto objetivo. Uma leitura incerta invalida a indicação e a reação pendente.
- Fale com **Vera** na entrada e escolha **Mira** ou **Pax**. O marcador acompanha a etapa. Procure **Nix** no arquivo e consulte o registro da entrega no Handbook com **Ctrl+Shift+J**. Os corações contam contribuições únicas registradas por personagem. Repetir uma fala não acumula pontos.
- **TUX-01** oferece três conversas curtas sobre computador, Linux e servidores. **Iris** dá acesso às bancadas de edição e revisão no laboratório da Aurora. As duas contas compartilham os arquivos da missão Revisão em Dupla. A entrega da carta e a validação da dupla desbloqueiam uma decisão sobre a chave do repetidor, em qualquer ordem.
- A escolha após The Silent Radio muda a conversa sobre a ordem de evacuação. As chaves e os vínculos pertencem à história. A permissão efetiva que abre o servidor continua validada pelo Linux.

## Implementação e limites

O [roteiro](../apps/godot/scripts/mundo/roteiro.gd) associa 32 sequências a personagens e chaves dos catálogos [PT](../apps/godot/i18n/pt.json) e [EN](../apps/godot/i18n/en.json). As 48 falas incluem encontros de uma página, aulas opcionais e cenas com vários locutores. Os sprites usam rotação, caminhada, retrato e sinais de expressão. A abertura e o encerramento têm um motivo musical sintetizado, sujeito à configuração de áudio.

O [Teatro](../apps/godot/scripts/mundo/teatro.gd) entra pelo menu da campanha e usa o roteador de entrada da estação. Ele recebe a validação filtrada por bancada, acompanha Aurora e os eventos de rádio e adia diálogos até a exploração. O sinal `evento(tipo, origem, valor)` comunica as transições. As bancadas trocam trabalho pelo laboratório de Revisão em Dupla. A ligação com outros computadores usa o diário e as mensagens do painel. O prólogo e as seis missões continuam em laboratórios isolados.

O campo opcional `historia` do save guarda uma contribuição por cena. O carregamento de saves antigos marca como passadas as cenas das missões já concluídas. A gravação de uma escolha usa a publicação existente do save e precede os efeitos. Reiniciar o laboratório preserva as lembranças adquiridas. O estado operacional do rádio e do farol depende de leituras atuais.

## Verificação

Depois de importar os recursos, rode `godot --headless --path apps/godot --script res://testes/teatro.gd`. A suíte cria saves temporários, injeta respostas determinísticas e percorre as duas rotas, o fluxo de câmera, o painel, as reações do rádio, a integração com Aurora e as escolhas de encerramento. O CTest cobre a semântica dos manifestos no Linux. Para a parte manual, use o [roteiro de playtest](playtest-first-flight.md) e verifique também se o jogador consegue localizar Vera, distinguir o destino da carta do objetivo no CRT e retomar a campanha após uma conversa.
