# Ambientes de laboratório

Imagens Linux versionadas dos laboratórios ([ADR 0004](../docs/adr/0004-podman-primeiro-qemu-depois.md)). Nenhuma imagem carrega credenciais pessoais ou segredos reutilizáveis.

| Imagem | Tag | Base | Uso |
| --- | --- | --- | --- |
| [lab-debian](lab-debian/Containerfile) | `localhost/terminal-heroes/lab-debian:0.3` | Debian 13 (trixie) slim fixado por digest | Backend Podman, M1 a M5 (com os usuários da Permission Gate) |

Para construir:

```sh
./build/libs/labd/labd imagem construir environments/lab-debian
```

Ao mudar o Containerfile, suba a versão na tag (constante `imagemPadrao` em `libs/labd/src/laboratorio/laboratorio_podman.hpp`) e no rótulo `org.opencontainers.image.version`.
