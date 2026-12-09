# Contribuindo com Terminal Heroes

O projeto é open source sob a [Licença MIT](LICENSE).

Toda alteração entra por Pull Request a partir de uma branch descritiva (`feat/...`, `fix/...`, `docs/...`).

1. Mantenha commits pequenos e coesos, em português ou inglês claros.
2. Compile sem warnings (`-Wall -Wextra -Wpedantic -Wconversion -Wshadow`) e rode `ctest`.
3. Mudanças de arquitetura, segurança ou dependências trazem um ADR em `docs/adr/`.
4. Documentação diferencia **implementado**, **testado**, **proposto** e **planejado**. Não descreva como pronto o que ainda não existe.

## Regras que não se negociam

- O shell do jogador nunca roda no host ([ADR 0005](docs/adr/0005-shell-nunca-no-host.md)).
- Processos são criados só com vetores de argumentos, nunca com `system()`, `popen()` ou strings de shell.
- Testes que dizem validar semântica do Linux rodam contra Linux real, não contra mocks. Testes que precisam do Podman e não o encontram saem com o código 77 (ignorado pelo CTest).
- Assets de terceiros só com licença aberta registrada em [THIRD_PARTY_ASSETS.md](THIRD_PARTY_ASSETS.md).
