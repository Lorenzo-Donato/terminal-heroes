# Contribuindo com Terminal Heroes

O projeto é open source sob a [Licença MIT](LICENSE).

Toda alteração entra por Pull Request a partir de uma branch descritiva (`feat/...`, `fix/...`, `docs/...`).

1. Mantenha commits pequenos e coesos, em português ou inglês claros.
2. Compile sem warnings (`-Wall -Wextra -Wpedantic -Wconversion -Wshadow`) e rode `ctest`, que inclui as fitness functions de arquitetura.
3. Mudanças de arquitetura, segurança ou dependências trazem um ADR em `docs/adr/`.
4. Documentação diferencia **implementado**, **testado**, **proposto** e **planejado**. Não descreva como pronto o que ainda não existe.

## Regras que não se negociam

- O shell do jogador nunca roda no host ([ADR 0005](docs/adr/0005-shell-nunca-no-host.md)).
- Processos são criados só com vetores de argumentos, nunca com `system()`, `popen()` ou strings de shell.
- Testes que dizem validar semântica do Linux rodam contra Linux real, não contra mocks. Testes que precisam do Podman e não o encontram saem com o código 77 (ignorado pelo CTest).
- Assets de terceiros só com licença aberta registrada em [THIRD_PARTY_ASSETS.md](THIRD_PARTY_ASSETS.md).

## Arquitetura e métricas

O labd segue portas e adaptadores ([ADR 0007](docs/adr/0007-arquitetura-hexagonal-e-fitness.md)). As regras de camadas, complexidade ciclomática (≤ 15), tamanho de função (≤ 80 linhas), parâmetros (≤ 6) e tamanho de arquivo (≤ 800 linhas) são conferidas por `tools/painel/gerar.py`:

```sh
pip install lizard==1.26.1
python3 tools/painel/gerar.py --checar   # só confere
python3 tools/painel/gerar.py            # confere e regenera docs/painel/
```

Regenere o painel no PR que muda código. Receitas para novo módulo, novo backend e nova fitness function estão no [guia do projeto](docs/guia/index.html).

O emulador de terminal (libghostty-vt) fica atrás da opção `TH_GHOSTTY`, porque a biblioteca é compilada pelo Zig 0.17:

```sh
pip install ziglang==0.17.1   # ou o Zig do site oficial, no PATH como "zig"
cmake -S . -B build -DBUILD_TESTING=ON -DTH_GHOSTTY=ON
```

Sem a opção, o resto do labd compila e testa normalmente. O CI sempre liga. A libghostty-vt é compilada para CPU genérica (`-Dcpu=baseline`), para o labd rodar em qualquer máquina. Ela só é recompilada quando `build/_deps/ghostty-src/zig-out` some: evite apagar a pasta `build` inteira à toa. O CI guarda essa pasta em cache pelo commit fixado da Ghostty.

Rótulos dos testes no CTest: `unidade`, `integracao`, `podman`, `fumaca` e `fitness`. No dia a dia:

```sh
ctest --test-dir build -j4                # tudo, em paralelo (as missões rodam cada uma no seu contêiner)
ctest --test-dir build -LE podman -j4     # só o que não precisa do Podman: segundos
ctest --test-dir build -R integracao_missao_silent-radio   # uma missão só
```

Os testes com o rótulo `podman` dependem da fixture `imagem_lab`, que constrói a imagem do laboratório uma vez antes deles. Cada manifesto de `content/missions` vira uma entrada `integracao_missao_<nome>`; uma missão validável sem casos adversariais em `tests/integracao_missao.cpp` falha.
