# 0010. Raiz só leitura com cota em tmpfs, Podman rootless conferido e rótulo antes de mexer

- **Status:** proposto
- **Data:** 2026-12-09

## Contexto

O laboratório já tinha limites de memória, CPU e processos, mas não de disco: um `dd` sem fim enchia o armazenamento do Podman no computador do jogador. No Podman rootless, `--storage-opt size=` só funciona com overlay sobre XFS com `pquota`, o que quase nenhum computador de jogador tem.

O labd também confiava que o Podman era rootless sem conferir, e reusava ou removia contêineres só pelo nome. Um contêiner do próprio usuário com nome parecido (por exemplo `th-algo`, criado à mão ou por outro programa) podia ser removido ou receber comandos do jogo.

## Decisão

1. **Disco.** A raiz do laboratório é só leitura (`--read-only`). As áreas onde o jogador e as missões escrevem são tmpfs com teto (`Limites::discoMiB`, padrão 128 MiB): `/home`, `/srv`, `/tmp` e `/var/tmp`, mais `/run` com 16 MiB. O Podman copia o conteúdo da imagem para o tmpfs na criação, com dono e permissões. As páginas de tmpfs também contam no limite de memória do contêiner.
2. **Rootless conferido.** Antes da primeira operação de um laboratório e antes de limpar órfãos, o labd lê `podman info` e só segue se o Podman disser que é rootless, se houver mapa de UIDs, se o root do contêiner for um usuário comum do host e se nenhum UID do contêiner virar o root do host. Se não, recusa com `ErroLaboratorio`.
3. **Rótulo antes de mexer.** Antes de reusar, executar, abrir sessão ou remover um laboratório pelo nome, o labd inspeciona o contêiner. Sem o rótulo `terminal-heroes=laboratorio`, ele recusa e não toca no contêiner. A remoção usa o ID conferido, não o nome.

## Alternativas consideradas

- **`--storage-opt size=`:** é a cota "certa", mas não funciona no Podman rootless comum. Seria uma proteção que só existe no papel.
- **Volume com sistema de arquivos em arquivo (loop):** precisa de root para montar.
- **Só vigiar o uso de disco e reiniciar o laboratório:** reage tarde e deixa o disco do jogador encher entre uma leitura e outra.
- **Deixar a raiz gravável e pôr tmpfs só em `/home` e `/tmp`:** o jogador ainda encheria o disco escrevendo em outro lugar como root de missão.

## Consequências

- Missões só gravam em `/home`, `/srv`, `/tmp`, `/var/tmp` e `/run`. Uma missão que precise mudar `/etc` (por exemplo criar usuários com `useradd`) vai precisar de um tmpfs com cópia em `/etc` ou de preparar isso na imagem. Fica para o manifesto de missão do M5.
- Tudo o que o jogador fez some quando o contêiner para, o que combina com o reset por recriação.
- Cada operação nova de um laboratório custa um `podman info` e um `podman container inspect` a mais. O resultado fica guardado no objeto, então só acontece uma vez por laboratório aberto.
- Rodar o labd como root, ou com um Podman rootful, deixa de funcionar de propósito. O teste de integração confere essa recusa e, no CI (`TH_EXIGIR_ROOTLESS=1`), falha se o Podman não for rootless.
