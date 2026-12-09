# Modelo de ameaças

O jogo executa um shell real escolhido pelo jogador. A regra central é que tudo o que o jogador digita acontece dentro de um laboratório descartável, nunca no computador que roda o jogo ([ADR 0005](adr/0005-shell-nunca-no-host.md)).

Estado: **parcialmente implementado**. A coluna "Hoje" diz o que existe e foi testado.

| Superfície | Ativo | Proteção planejada | Hoje |
| --- | --- | --- | --- |
| Shell do jogador | Arquivos, credenciais e processos do host | PTY aberto só dentro do laboratório; sem volumes do host; sem sockets do Podman/Docker; `no-new-privileges`; capacidades mínimas | Laboratório Podman criado com essas regras. O teste de integração confere que arquivos e home do host são invisíveis, que não há sockets de contêiner e que `NoNewPrivs` está ativo. Sessão interativa (M2): PTY do host só alimenta o `podman exec -it`; o shell roda no laboratório, testado em `integracao_podman` |
| Recursos | CPU, memória, disco e processos | `--memory`, `--cpus`, `--pids-limit`; raiz só leitura e áreas graváveis em tmpfs com teto ([ADR 0010](adr/0010-disco-e-dono-do-laboratorio.md)); limite de saída por sessão; scrollback limitado | Limites aplicados; o teste confere `pids.max` e `memory.max` quando o cgroup v2 é visível, e que um `dd` de 200 MiB para em "No space left" e a raiz recusa escrita até do root. Saída de cada comando limitada a 1 MiB e prazo por comando, com o grupo de processos encerrado ao estourar |
| Podman do jogador | Contêineres e imagens do usuário que não são do jogo; o host como root | Só Podman rootless; nunca mexer num contêiner sem o rótulo do jogo | O labd confere em `podman info` que o Podman é rootless e que nenhum UID do contêiner vira root do host, e recusa se não for. Antes de reusar, executar ou remover pelo nome, confere o rótulo `terminal-heroes=laboratorio` e remove pelo ID conferido. Testado com um contêiner sem rótulo em `integracao_podman` |
| Rede | Rede local e internet do jogador | Laboratório começa com `--network=none`; redes virtuais próprias só em missões de rede (M6+) | `--network=none` fixo; o teste confere que só existe a interface `lo` |
| Comandos montados pelo labd | O próprio host | Só vetores de argumentos, sem `system()`/`popen()`; nomes validados por lista de caracteres permitidos | Executor POSIX só com `execvp`; identificadores validados; fitness functions proíbem `system()`/`popen()` e `fork`/`exec` fora do adaptador |
| Sequências de terminal | Clipboard, título e links do host | Ignorar OSC 52 (clipboard) e títulos; links só com ação explícita | A libghostty-vt roda sem callbacks de clipboard, título nem notificação, e `emulador_ghostty` confere que OSC 52 não aparece nem gera resposta. Colar filtra ESC e controles antes de chegar ao shell (`protocolo`) |
| Protocolo frontend ↔ labd | Autorização do que executar | Canal privado (stdio do filho, [ADR 0009](adr/0009-protocolo-por-stdio.md)); o labd resolve laboratório, identidade e comando a partir da missão, nunca de campos livres do frontend | Implementado: só `missao` é aceita para abrir sessão; campos extras são ignorados; limites de tamanho e de sessões. Testado em `protocolo` e de ponta a ponta |
| Validação | Integridade do progresso | Validador fora da sessão do jogador, por acesso efetivo; jogador sem root na Permission Gate ([ADR 0006](adr/0006-validacao-por-estado-de-fora.md)) | Não se aplica ainda (M5) |
| VM (M6) | Host e imagens-base | QEMU sem janela; QMP em socket privado do labd; imagem-base somente leitura com overlay descartável; dispositivos mínimos | Não se aplica ainda |
| Conteúdo importado (futuro) | Host | Manifestos validados por schema; nada de scripts de provisionamento executados no host | Não se aplica ainda |

## O que continua fora do nosso controle

- Contêiner rootless compartilha o kernel do host. Uma falha do kernel ou do Podman pode quebrar o isolamento. A VM do M6 é uma fronteira mais forte, mas também não é absoluta.
- Quem controla o executável ou administra a máquina pode editar o save, ler as soluções no código e alterar o laboratório. O progresso não é prova de autoria.
- Num Podman rootless com cgroup v1, o próprio Podman ignora os limites de memória, CPU e processos (avisa "Resource limits are not supported"). A cota de disco em tmpfs continua valendo. Distribuições atuais usam cgroup v2.
- O jogo depende do Podman e do QEMU instalados no sistema. Versões desatualizadas carregam suas próprias falhas.
