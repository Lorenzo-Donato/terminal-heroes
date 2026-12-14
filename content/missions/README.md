# Missões

Manifestos declarativos das missões, conforme o [ADR 0006](../../docs/adr/0006-validacao-por-estado-de-fora.md). Cada `<nome>.json` é embutido no labd na compilação; o jogo manda só o nome da missão.

```json
{
  "versao": 1,
  "nome": "permission-gate",            // o que o jogo manda em abrir_sessao (igual ao nome do arquivo)
  "laboratorio": "th-permission-gate",  // contêiner da missão
  "usuario": "penguin",                 // quem joga (nunca root)
  "host": "oficina",                    // rótulo no prompt
  "titulo": "The Permission Gate",
  "preparacao": [                       // estado inicial, rodado ao criar e ao reiniciar o laboratório
    {"como": "root", "comando": ["tee", "/srv/oficina/porta.conf"], "entrada": "..."}
  ],
  "dicas": ["a mais vaga", "...", "a mais direta"],  // o pinguim da estação dá uma por vez
  "objetivos": [
    "Texto só de orientação",           // sem conferência
    {"texto": "A porta lê a configuração",
     "verificacoes": [{"como": "porta", "comando": ["cat", "/srv/oficina/porta.conf"], "espera": "sucesso", "saida": "..."}]}
  ]
}
```

- **Versão do formato.** O schema exige `"versao": 1` nos manifestos do repositório. O labd ainda lê documentos legados sem esse campo como versão 1 e recusa versões incompatíveis.
- **Terminais** podem ser declarados em `terminais`, com até quatro perfis `{"id", "usuario", "papel"}`. O jogo envia a identidade do PC e o labd escolhe a conta do perfil. Todos usam o laboratório da mesma missão. Os manifestos sem perfis continuam disponíveis no CRT com a conta padrão.
- **Comandos** são vetores de argumentos, sem shell. A raiz do laboratório é só leitura: usuários e grupos nascem na imagem ([lab-debian](../../environments/lab-debian/Containerfile)); a preparação cria arquivos em `/home`, `/srv` e `/tmp`.
- **Verificações** rodam cada uma como a identidade dela (`podman exec --user`), fora da sessão do jogador. Conferem o acesso efetivo: `espera: sucesso` quando aquela identidade deve conseguir, `falha` quando deve continuar impedida. `saida`, se presente, precisa ser o stdout exato.
- **Validação em lote.** `validacao_em_lote: true` agrupa até 32 verificações e sondas da conta não privilegiada da missão quando elas usam apenas códigos de saída. Um prazo individual impede que uma entrega bloqueada suspenda as demais. O mesmo manifesto pode executar verificações com outras contas, entrada ou saída esperada individualmente, incluindo as verificações de integridade de Before the Storm.
- **Completa** quando todos os objetivos têm verificações e todas passam. Uma missão só de orientação (como `treino`) não é validável.
- Toda missão validável traz testes adversariais contra Podman real (`libs/labd/tests/integracao_missao.cpp`): soluções diferentes passam e permissão demais não passa.

| Missão | Ensina | Solução esperada | Recusado |
| --- | --- | --- | --- |
| `treino` | whoami, pwd, ls (só orientação, usada nos testes) | — | — |
| `first-boot` | echo, redirecionamento, cd, pwd, ls, cat e diagnóstico de caminhos | cinco entregas em `~/`, incluindo o boletim recuperado e a interpretação do erro | caminho incorreto, arquivos ausentes, ilegíveis ou com conteúdo divergente |
| `who-am-i` | cat, echo, whoami, id, `>` | a palavra-código em `~/resposta.txt` (primeiro, só com cat e echo), `whoami > ~/identidade.txt`, `id -u` ou `id` inteiro em `~/uid.txt`; maiúsculas e espaços em volta não importam | outro usuário, uid errado, a resposta no arquivo errado |
| `forgotten-manual` | man, --help, ls -a, wc, sort | o código do arquivo oculto, a contagem de linhas (com ou sem o nome do arquivo), os nomes ordenados | o arquivo errado, contagem errada, nomes fora de ordem |
| `home-for-everything` | mkdir, mv, rm, `*` | pastas `fotos` e `notas`, cada arquivo movido, os `.tmp` apagados | copiar em vez de mover, apagar tudo |
| `before-the-storm` | cd, pwd, cp, `cp -r`, caminhos absolutos e relativos | a pasta `mapas` inteira em `/srv/backup`, o diário mais recente como `diario.txt`, o caminho absoluto da pasta do farol em `~/caminho.txt` | mover em vez de copiar, `cp` sem `-r`, o diário errado, caminho relativo ou pasta errada |
| `silent-radio` | grep, `grep -c`, wc, `\|`, sed | as linhas de erro em `~/erros.log`, o total, a antena norte, `frequencia=147.30` com o resto intacto | `grep -i` (pega "nenhum erro"), antena errada, reescrever o `radio.conf` |
| `permission-gate` | ls -l, stat, id, groups, chmod, chgrp, setfacl | arquivo do grupo `oficina` com 640, ou ACL `u:porta:r` | 777, 644, 660, mexer no conteúdo |
| `two-penguin-review` | cp, edição de filtros, sh, redirecionamento e autoria | `penguin` corrige a cópia em `/srv/antenas/entrega/listar.sh`; `visitante` executa a entrega e grava `/srv/antenas/revisao/relatorio.txt` | script original, saída fixa, relatório incorreto ou autoria trocada |
| `log-watch` | grep, awk/cut, `\|`, `sort -u`/`uniq`, `chmod +x`, scripts Bash (`$1`) | `~/alertas.log` com as linhas `ERROR`, `~/setores.txt` com setores únicos em ordem alfabética e `~/ronda.sh` executável contando `ERROR` no log recebido em `$1` | linhas `WARN`, symlink para gabarito, setores duplicados, script sem `+x` ou saída fixa |
| `service-pulse` | `>>`, `2>`, serviços em segundo plano, `SIGHUP` (`kill -HUP`), `SIGTERM` (`kill -TERM`) | `verificar.sh >> ~/diario-gerador.txt 2> ~/erros-gerador.log`, `modo=estavel` em `/srv/gerador/conf/pulso.conf` e `/srv/gerador/pulso.sh &` ativo recarregado com `SIGHUP` | sobrescrever cabeçalho com `>`, estado fabricado sem processo vivo, serviço em `instavel` sem `SIGHUP` |

A ordem da campanha fica no jogo (`apps/godot/scripts/mundo/campanha.gd`): o CRT abre a primeira missão não concluída, e a Permission Gate, a última, destrava a porta do servidor. `dicas` vão da mais vaga à mais direta, e o pinguim da estação dá uma por conversa.

Revisão em Dupla é uma atividade paralela com Aurora. As duas bancadas usam o mesmo laboratório. Cada conta pode gravar na própria pasta e ler a entrega. A validação roda o script com a conta de serviço `porta` e confere a autoria dos arquivos pelo Linux.

Ao rodar `ponta_a_ponta.gd` localmente, use armazenamento Podman descartável. O teste recria os laboratórios da Permission Gate e da Revisão em Dupla. O cenário da dupla usa um save temporário separado.

## Rota dos Sinais

`signal-route` inicia o currículo avançado opcional. Recompile o labd para embutir o manifesto. A missão usa dois processos servidores independentes no mesmo contêiner, sob contas distintas, comunicando-se por TCP em `127.0.0.1`. Não há portas publicadas, acesso externo ou máquinas virtuais adicionais.

1. No Norte, rode `echo 24101 > ~/porta` e depois `perl /srv/rota.pl`. Espere `LISTEN`.
2. Use F10, G e E para chegar ao Sul. Rode `echo 24102 > ~/porta` e depois `perl /srv/rota.pl` em até três minutos. Se expirar, reinicie primeiro o programa do Norte e depois o do Sul.
3. Compare `cat ~/recibo` nos dois PCs. O Sul envia NIX e o Norte responde AURORA em uma segunda conexão. Os dois processos terminam após a troca.

O validador confere conteúdo das portas, conteúdo e proprietário dos recibos. Os arquivos podem ser reproduzidos manualmente. A prova da troca TCP ocorre no teste de integração, que executa os dois processos, também verifica a ausência do par e altera e recupera uma porta. Rode `ctest --test-dir build -R signal-route --output-on-failure` após compilar os testes.

## Estação Linux

Recompile o labd para embutir `linux-station.json`. A bancada `pc-atlas` usa o usuário penguin no laboratório isolado th-linux-station. O validador lê os arquivos pessoais 1, 2, 3 e 4. Cada um deve conter exatamente uma linha com o endereço esperado, respectivamente `/home`, `/`, `/var/log` e `/home/penguin`. A atividade aceita soluções equivalentes e não verifica o histórico de comandos nem tenta inferir a pasta do processo interativo. A conquista entra no save e as placas dependem da leitura atual. Para testar, rode `ctest --test-dir build -R linux-station --output-on-failure`.
