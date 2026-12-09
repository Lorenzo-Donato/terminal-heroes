# 0005. O shell do jogador nunca roda no host

- **Status:** aceito
- **Data:** 2026-12-09

## Contexto

Um dos checklists iniciais previa "Bash via PTY" antes de "Bash dentro de um laboratório isolado". O jogador deve poder fazer coisas destrutivas no laboratório sem nenhum efeito no computador real.

## Decisão

- Todo PTY de jogador é aberto do lado Linux do laboratório (`podman exec -it` no M2; SSH ou PTY no convidado no M6). Não existe caminho no código que abra um shell do host para o jogador.
- O labd cria processos só com vetores de argumentos (`execvp` e equivalentes). Nada passa por `system()`, `popen()` ou interpolação em string de shell.
- Nomes de laboratório, imagem e usuário são validados contra listas de caracteres permitidos antes de virarem argumento.
- Laboratórios não montam diretórios do host, não recebem sockets do Podman/Docker e começam sem rede.
- Sequências do terminal que tentam ler ou escrever o clipboard do host, mudar o título ou abrir links são ignoradas ou exigem ação explícita do jogador.

## Alternativas consideradas

- **Shell do host com usuário restrito:** depende da configuração de cada máquina e falha aberto.
- **Flag de desenvolvedor para shell no host:** não entra no código de produção. Testes que precisam de um processo local usam programas próprios de teste, não um shell interativo.

## Consequências

A função que monta os comandos do Podman (`laboratorio/comando_podman`) é o único lugar que conhece a linha de comando do backend e tem testes que vigiam essas regras. O [modelo de ameaças](../seguranca.md) detalha o que continua fora do nosso controle.
