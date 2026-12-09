# Protocolo frontend ↔ labd (rascunho)

Estado: **proposto**, para implementação no M2.

## Transporte

- Linux: Unix socket em `$XDG_RUNTIME_DIR/terminal-heroes/labd.sock`, permissão `0600`.
- Windows: named pipe com ACL só do usuário atual.
- Mensagens JSON, uma por linha (JSON Lines), UTF-8. Dados binários do terminal nunca passam crus: o labd envia o estado da grade.

## Princípio de autorização

O frontend envia **intenções** com identificadores do conteúdo (`missao`, `entidade`). O labd resolve laboratório, host, usuário e diretório a partir do manifesto da missão. Campos como usuário, imagem ou comando nunca são aceitos do frontend.

## Mensagens iniciais

| Direção | Tipo | Campos principais |
| --- | --- | --- |
| jogo → labd | `abrir_sessao` | `missao`, `entidade`, `colunas`, `linhas` |
| labd → jogo | `sessao_aberta` | `sessao`, `host` (rótulo para exibição) |
| jogo → labd | `tecla` | `sessao`, `tecla`, `modificadores`, `texto` |
| jogo → labd | `colar` | `sessao`, `texto` |
| jogo → labd | `redimensionar` | `sessao`, `colunas`, `linhas` |
| labd → jogo | `grade` | `sessao`, `revisao`, `linhas_alteradas`, `cursor` |
| jogo → labd | `ocultar` / `mostrar` | `sessao` (só muda a frequência de envio da grade) |
| labd → jogo | `evento_missao` | `missao`, `objetivo`, `estado` |
| jogo → labd | `reiniciar_laboratorio` | `missao` |

Versões do protocolo são negociadas numa mensagem `ola` com `versao` no início da conexão.
