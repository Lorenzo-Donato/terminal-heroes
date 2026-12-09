# 0007. labd em camadas com portas e adaptadores, vigiado por fitness functions

- **Status:** aceito
- **Data:** 2026-12-09

## Contexto

O M1 traz o primeiro código com efeito real: criar laboratórios, executar processos e falar com o Podman. Sem uma fronteira clara, a chamada de processos se espalha pelo código, os testes passam a exigir Podman para tudo e trocar de backend (QEMU no M6) vira reescrita. O Ovelhas Elétricas mostrou o valor de medir o grafo de dependências e a complexidade no CI (ADR 0019 daquele projeto), porque um desenho só no papel deixa de ser verdade sem ninguém perceber.

## Decisão

O labd é organizado em quatro módulos com dependências num só sentido, no estilo portas e adaptadores (arquitetura hexagonal):

```
nucleo        vocabulário e portas: ExecutorDeProcessos, PedidoProcesso, identificadores (só biblioteca padrão)
  ├── processo     adaptador POSIX da porta: fork/exec, grupo de processos, prazo, limite de saída
  └── laboratorio  interface Laboratorio e backend Podman, que fala com o sistema só pela porta
app           executável labd: linha de comando, diagnóstico e montagem das peças
```

- `processo` e `laboratorio` não se conhecem. O backend recebe o executor por injeção, então os testes de unidade usam um executor falso e os de integração usam o real com o Podman.
- Alta coesão: cada módulo muda por um motivo só (vocabulário, sistema operacional, backend, interface com o usuário).
- `tools/painel/gerar.py --checar` roda no CTest (teste `arquitetura`) e no CI, e falha se:
  - uma dependência violar as camadas ou formar ciclo;
  - `nucleo` incluir algo além da biblioteca padrão C++;
  - aparecer `system()` ou `popen()` ([ADR 0005](0005-shell-nunca-no-host.md));
  - `fork`/`exec` aparecer fora de `processo`;
  - o literal `"podman"` aparecer fora de `laboratorio/comando_podman.*`;
  - uma função passar de complexidade ciclomática 15, de 80 linhas ou de 6 parâmetros, ou um arquivo passar de 800 linhas (C++ e GDScript);
  - um módulo não for exercitado por nenhum teste.
- O mesmo script gera `docs/painel/arquitetura.html`, com métricas de acoplamento (Ca, Ce, instabilidade, abstração, distância da sequência principal), distribuição de complexidade, funções mais complexas, inventário de testes e histórico.
- Testes por rótulo no CTest: `unidade`, `integracao` (processos e Podman reais), `fumaca` (executável) e `fitness`.

## Alternativas consideradas

- **MVC:** serve a aplicações com interface e estado de tela. No labd não há tela; o problema é isolar o sistema operacional e o backend. No frontend Godot, cenas e scripts já separam apresentação de dados, e a regra é que nenhuma decisão sobre o laboratório fique ali ([ADR 0002](0002-godot-mais-labd.md)).
- **Um único módulo com classes bem nomeadas:** compila mais rápido, mas nada impede a próxima inclusão no sentido errado.
- **Framework de teste externo (Catch2, GoogleTest):** os testes usam um cabeçalho de verificação próprio de 40 linhas, sem dependência para baixar. Reavaliar se os testes crescerem a ponto de precisar de fixtures e relatórios.

## Consequências

- Novo código que cria processos entra em `processo`; novo backend entra em `laboratorio` implementando `Laboratorio`.
- Um módulo novo (`terminal` no M2, `campanha` no M5) exige atualizar `CAMADAS` em `tools/painel/gerar.py` e este ADR.
- Um PR que estoure um limite quebra o CI. A saída é dividir a função ou, em caso justificado, mudar o limite neste ADR.
