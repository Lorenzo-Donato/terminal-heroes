# The Station Never Sleeps

## Etapa 1: isolamento de campanhas

O defeito foi confirmado: os slots guardavam conquistas em JSON diferentes, mas `SessoesDeMissao` abria sempre o nome de laboratório do manifesto. Uma entrega no slot 1 aparecia também no slot 2. A limpeza automática considerava órfão qualquer laboratório fora dos nomes fixos dos manifestos. As áreas graváveis são tmpfs: parar o contêiner perde arquivos, e a reabertura anterior recriava a missão silenciosamente.

O save versão 2 inclui `campanha`, com 128 bits aleatórios. Essa identidade é gravada antes de iniciar o Linux, sobrevive à troca de slot e entra no argv de `labd servir --campanha ID`. O labd fixa a campanha por conexão e resolve o nome `th-c-ID-laboratorio` internamente. Imagens, usuários, limites e comandos continuam vindo do manifesto. Nenhum pedido JSON troca de campanha. Dois PCs da mesma missão continuam no mesmo laboratório da campanha.

Novo jogo gera outra identidade. Apagar um slot remove somente seu JSON; sobrescrever não reutiliza o Linux anterior. Uma missão reiniciada afeta apenas o laboratório da campanha atual. A limpeza genérica preserva todos os nomes reservados `th-c-`, inclusive campanhas de outra janela. Os arquivos JSON são substituídos por rename depois da escrita em arquivo temporário. Se não puder gravar a identidade, a estação não inicia o Linux.

Save ilegível, versão desconhecida ou versão 2 com identidade inválida bloqueiam a gravação e a abertura do laboratório. Esses casos não geram uma campanha nova sobre as conquistas existentes. A migração automática é limitada aos metadados legados da versão 1.

O adaptador POSIX mantém uma trava não bloqueante por campanha, com arquivo privado e descritor close-on-exec. Outra instância da mesma campanha falha com diagnóstico bilíngue; campanhas diferentes operam em paralelo. O fechamento libera a trava sem apagar seu inode. O teste verifica encerramento do labd por EOF, permitindo reabertura.

## Limites desta etapa

Os arquivos persistem entre sessões enquanto o laboratório permanece ativo. Com um [checkpoint manual](thinking-station.md#checkpoint-manual), o labd também restaura os arquivos de trabalho após uma parada. Um laboratório parado sem checkpoint retorna erro bilíngue e exige reset explícito.

Saves antigos mantêm as conquistas e recebem identidade própria na primeira entrada. O Linux legado era compartilhado, portanto não pode ser atribuído automaticamente a um slot. Os laboratórios legados não são importados nem apagados por esta migração. Copiar um save versão 2 copia a identidade: a trava impede abri-lo simultaneamente; isso não cria uma campanha independente.

O encerramento do wrapper WSL e a liberação de PTYs precisam de ensaio adicional no Windows. O teste automatizado cobre o processo Linux por EOF.

### Descarte explícito disponível no labd

`labd campanha remover ID` remove os laboratórios da identidade hexadecimal de 32 caracteres indicada. Use somente uma identidade de campanha já descartada; o comando não apaga nem altera os arquivos JSON dos slots. A identidade está no campo `campanha` do save, não no número do slot. O descarte do Linux é definitivo.

O comando adquire a mesma trava usada por `servir --campanha`, recusa campanha em uso, exige Podman rootless e lista somente contêineres com o rótulo do jogo. O filtro exige o prefixo completo `th-c-ID-`. Cada candidato tem nome e rótulo conferidos novamente e é removido pelo ID inspecionado. Isso inclui laboratórios de missões antigas daquela identidade; outros slots e laboratórios legados ficam preservados. Repetir o comando é seguro quando os recursos já foram removidos. Se houver falha no meio, o comando retorna erro; a repetição completa o descarte restante.

Ao confirmar exclusão ou substituição de um slot, a interface registra uma pendência por identidade em `user://saves/descarte` antes de alterar o JSON. Se o jogo fechar entre essas etapas, o slot ainda referencia a campanha e protege seu Linux. Cópias em outros slots também adiam o descarte. A fila protege os arquivos de save dessa instalação e não tem como detectar cópias exportadas para fora dela.

O jogo reprocessa a fila ao abrir o menu, após confirmar a alteração e a cada 30 segundos. O labd roda em um processo separado, um descarte por vez. Se a campanha estiver ocupada ou o comando falhar, a pendência fica no disco. Apenas a saída com código zero retira a pendência. Slots já removidos antes desta versão só podem ser descartados pelo comando explícito com a identidade conhecida.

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
- [x] Checkpoint manual limitado com restauração após parar o laboratório, escrita atômica, permissões e autoria preservadas.
- [x] Checkpoints automáticos do trabalho parcial e de edições pós-conclusão.
- [x] Conquista confirmada após publicar o checkpoint validado. Recuperação testada após falha de escrita, queda do labd e interrupção de reset.
- [ ] Repetir a verificação após reinicialização do WSL no Windows.
- [x] Comando explícito de descarte no labd, com trava, seleção por identidade, inspeção e regressão real de preservação de outro slot.
- [x] Integrar descarte à interface com fila em disco e execução assíncrona.
- [ ] Migração assistida do Linux legado.
- [ ] Encerramento supervisionado no Windows/WSL, sem respostas antigas após trocar save.
- [ ] Abstração reutilizável de equipamentos, IDs semânticos dos objetivos e escalonamento das observações. Rádio como primeiro consumidor.
- [x] Penguin Brain determinístico com consultas por parceiro e explicações em PT/EN. Cada parceiro usa o laboratório da missão em uma bancada já aberta. A conversa exibe a última leitura aceita e solicita outra de forma assíncrona. A próxima pista usa os resultados atualizados.
- [ ] Sessão exclusiva para ações autônomas de NPCs. Hoje o NPC apenas pede validação. Ele não digita no shell do jogador.
- Para testar Aurora com dois PCs, execute `godot --headless --path apps/godot --script res://testes/ponta_a_ponta.gd -- dupla` com o labd, Ghostty e Podman preparados. O teste também cobre reabertura, reset, queda do rádio e descarte do save temporário.
- [ ] Missão cooperativa de processos, somente após concluir os fundamentos anteriores.
- [ ] ABNT2 físico e som audível nos ambientes suportados; benchmarks antes/depois.

Esta etapa começou com o isolamento dos laboratórios e agora inclui a recuperação de trabalho e de resets interrompidos. A integração completa dos equipamentos e NPCs e a missão cooperativa permanecem no roadmap.
