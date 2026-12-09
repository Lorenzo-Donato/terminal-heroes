# 0006. Validar missões pelo estado real, de fora da sessão do jogador

- **Status:** aceito
- **Data:** 2026-12-09

## Contexto

No Ovelhas Elétricas, as missões de estado são checadas por SQL booleano com uma conexão limpa e identidades separadas (ADRs 0006 e 0018 daquele projeto). Em Terminal Heroes, o jogador pode chegar ao mesmo estado por caminhos diferentes (chmod octal ou simbólico, chgrp, ACL, um script) e, quando for root no convidado, pode falsificar saídas de comandos.

## Decisão

- Cada missão declara estado inicial, invariantes e estado final esperado num manifesto em `content/missions/`.
- O validador roda no labd, em processos próprios (`podman exec --user <identidade>` no M5), nunca dentro da sessão interativa do jogador.
- Permissões são conferidas por **acesso efetivo**: a identidade autorizada consegue, a não autorizada continua impedida, e nada fora do objetivo foi alterado. `chmod 777` não passa.
- Na Permission Gate o jogador não é root no laboratório.
- Sondas rodam com frequência controlada (0,5 a 1 s) e timeout, nunca a cada frame.

## Alternativas consideradas

- **Comparar o comando digitado com um gabarito:** contraria o princípio de aceitar estratégias diferentes.
- **Agente dentro do convidado:** útil no M6, mas falsificável por quem tem root; precisa de observação externa complementar.

## Consequências

Cada missão nova traz testes adversariais (nomes com espaço, links, ACL, permissão excessiva) rodando contra Linux real. Testes com mocks não contam como validação de semântica do sistema operacional.
