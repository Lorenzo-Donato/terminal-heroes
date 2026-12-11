# The Station Never Sleeps

## Etapa 1: isolamento de campanhas

O defeito foi confirmado: os slots guardavam conquistas em JSON diferentes, mas `SessoesDeMissao` abria sempre o nome de laboratório do manifesto. Uma entrega no slot 1 aparecia também no slot 2. A limpeza automática considerava órfão qualquer laboratório fora dos nomes fixos dos manifestos. As áreas graváveis são tmpfs: parar o contêiner perde arquivos, e a reabertura anterior recriava a missão silenciosamente.

O save versão 2 inclui `campanha`, com 128 bits aleatórios. Essa identidade é gravada antes de iniciar o Linux, sobrevive à troca de slot e entra no argv de `labd servir --campanha ID`. O labd fixa a campanha por conexão e resolve o nome `th-c-ID-laboratorio` internamente. Imagens, usuários, limites e comandos continuam vindo do manifesto. Nenhum pedido JSON troca de campanha. Dois PCs da mesma missão continuam no mesmo laboratório da campanha.

Novo jogo gera outra identidade. Apagar um slot remove somente seu JSON; sobrescrever não reutiliza o Linux anterior. Uma missão reiniciada afeta apenas o laboratório da campanha atual. A limpeza genérica preserva todos os nomes reservados `th-c-`, inclusive campanhas de outra janela. Os arquivos JSON são substituídos por rename depois da escrita em arquivo temporário. Se não puder gravar a identidade, a estação não inicia o Linux.

Save ilegível, versão desconhecida ou versão 2 com identidade inválida bloqueiam a gravação e a abertura do laboratório. Esses casos não geram uma campanha nova sobre as conquistas existentes. A migração automática é limitada aos metadados legados da versão 1.

O adaptador POSIX mantém uma trava não bloqueante por campanha, com arquivo privado e descritor close-on-exec. Outra instância da mesma campanha falha com diagnóstico bilíngue; campanhas diferentes operam em paralelo. O fechamento libera a trava sem apagar seu inode. O teste verifica encerramento do labd por EOF, permitindo reabertura.

## Limites desta etapa

**Ainda não há restauração durável do Linux após parar o contêiner ou reiniciar o WSL/host.** Os arquivos persistem entre sessões enquanto o laboratório permanece ativo. Para campanhas identificadas, abrir um laboratório parado agora retorna erro bilíngue e preserva o contêiner; somente reset explícito recria a missão. Não se apresenta um Linux reinicializado como se fosse uma restauração.

Saves antigos mantêm as conquistas e recebem identidade própria na primeira entrada. O Linux legado era compartilhado, portanto não pode ser atribuído automaticamente a um slot. Os laboratórios legados não são importados nem apagados por esta migração. Copiar um save versão 2 copia a identidade: a trava impede abri-lo simultaneamente; isso não cria uma campanha independente.

Campanhas apagadas ou sobrescritas conservam seus laboratórios antigos. A coleta precisa ser explícita e limitada às identidades que o jogador decidiu remover. Nenhuma limpeza global deve deduzir que uma campanha de outra instalação está abandonada. O encerramento do wrapper WSL e a liberação de PTYs precisam de ensaio adicional no Windows; o teste automatizado cobre o processo Linux por EOF.

## Verificação

`tools/ci/testar_isolamento_saves.py /caminho/do/labd` usa três identidades aleatórias em Podman rootless real. A entrega entra por PTY; a validação passa em A e falha em B. O teste verifica arquivos independentes, reconexão, reset de B preservando A, uma terceira campanha vazia, rejeição da segunda instância de A e abertura de laboratório parado sem recriação. O finally encerra os clientes e remove apenas os três nomes gerados pelo teste. Fora do CI, executar com `CONTAINERS_STORAGE_CONF` apontando para armazenamento descartável.

As suítes Godot cobrem persistência da identidade, slots distintos, sobrescrita, tradução e transporte da identidade no argv. Os testes C++ cobrem CLI malformada, trava e proteção da limpeza genérica. A raiz somente leitura, tmpfs com cotas, rootless, rede desabilitada, limites de CPU/memória/processos e capacidades permanecem obrigatórios.

O perfil existente foi repetido em 11/12/2026 com Godot 4.7.2, X11/WSLg e Mesa llvmpipe, limite de 60 FPS. A referência é a amostra de A Living Station na mesma máquina; não é um ensaio estatístico de desempenho. Este perfil usa o terminal e laboratório de treino, sem medir abertura ou recuperação de uma campanha.

| Medida | Referência anterior | Após isolamento |
| --- | ---: | ---: |
| FPS no final | 59 | 58 |
| Quadro ocioso p95 | 30,72 ms | 32,91 ms |
| Eco p50 / p95 | 44,47 / 50,04 ms | 33,36 / 52,05 ms |
| Saída de 4.000 linhas | 49,83 ms | 49,22 ms |
| Grades / bytes | 24 / 35.632 | 24 / 34.863 |

O perfil sintético permaneceu em 0 linhas reconstruídas para 12 atualizações de cursor e 12 para 12 mudanças de uma linha; grade de 1.988 bytes. Essas amostras não justificam alteração no protocolo JSON. ABNT2 físico e som audível ainda não foram confirmados; o WSLg novamente usou driver de áudio mudo.

## Backlog em ordem obrigatória

- [x] Identidade persistida por campanha, namespace Linux e reset independente.
- [x] Bloquear duas instâncias concorrentes da mesma campanha.
- [x] Proteger campanhas da limpeza genérica e detectar perda do tmpfs sem reset implícito.
- [ ] Restauração durável com checkpoints limitados, escrita atômica, permissões/autoria preservadas e revisão de segurança. Não substituir tmpfs por volume sem cota ou montagem do host.
- [ ] Sincronização entre confirmação do checkpoint, conquistas e consequências do mundo; recuperação após falhas de escrita, queda do labd e reinício do WSL.
- [ ] Exclusão explícita e assíncrona dos recursos da campanha removida; migração assistida do Linux legado.
- [ ] Encerramento supervisionado no Windows/WSL, sem respostas antigas após trocar save.
- [ ] Abstração reutilizável de equipamentos, IDs semânticos dos objetivos e escalonamento das observações. Rádio como primeiro consumidor.
- [ ] Penguin Brain determinístico com ações autorizadas pelo labd, sessão própria e explicações bilíngues.
- [ ] Missão cooperativa de processos, somente após concluir os fundamentos anteriores.
- [ ] ABNT2 físico e som audível nos ambientes suportados; benchmarks antes/depois.

Esta etapa entrega a contenção do compartilhamento de laboratórios. A sincronização durável completa, a abstração dos equipamentos, o NPC e a missão nova permanecem pendentes; nenhuma dessas funcionalidades é simulada.
