#!/usr/bin/env bash
# Instala ou atualiza a parte Linux do Terminal Heroes: o labd pronto e a imagem do laboratório
# (ADR 0012). O instalar.sh (Linux) e o instalar.ps1 (dentro do WSL, no Windows) chamam este script,
# que pode rodar quantas vezes quiser: só baixa o que mudou desde a última vez.
#
#   instalar-labd.sh <endereço do release> <versão>
#
# Não compila nada e não precisa de Godot, GCC, CMake ou Zig: tudo chega pronto do release, com o
# sha256 conferido contra o SHA256SUMS do mesmo release.
set -euo pipefail

BASE="$1"
VERSAO="$2"
DESTINO="$HOME/.local/share/terminal-heroes"
IMAGEM="localhost/terminal-heroes/lab-debian"
TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT

if [ "$(id -u)" = 0 ]; then
    echo "Rode com o seu usuário, não como root: o Podman do jogo precisa ser rootless." >&2
    exit 1
fi

faltam=()
if command -v dpkg-query >/dev/null; then
    for pacote in podman uidmap passt fuse-overlayfs curl ca-certificates; do
        dpkg-query -W -f='${Status}' "$pacote" 2>/dev/null | grep -q 'ok installed' || faltam+=("$pacote")
    done
elif ! command -v podman >/dev/null || ! command -v curl >/dev/null; then
    echo "Instale o Podman e o curl pelo gerenciador de pacotes da sua distribuição e rode de novo." >&2
    exit 1
fi
if [ "${#faltam[@]}" -gt 0 ]; then
    echo "== Instalando ${faltam[*]} (só da primeira vez; o sudo pede a sua senha do Linux)"
    # Um espelho no meio de uma sincronização faz o update falhar por alguns minutos; os índices que
    # já estão aqui continuam assinados e válidos.
    sudo apt-get -o Acquire::Retries=3 update || echo "aviso: a lista de pacotes não atualizou por completo" >&2
    sudo apt-get -o Acquire::Retries=3 install -y "${faltam[@]}"
fi

if [ "$(podman info --format '{{.Host.Security.Rootless}}' 2>/dev/null)" != true ]; then
    echo "O Podman não está em modo rootless (sem root). Confira /etc/subuid e /etc/subgid." >&2
    exit 1
fi

curl -fsSL -o "$TEMP/SHA256SUMS" "$BASE/SHA256SUMS"
hash_de() { grep " $1\$" "$TEMP/SHA256SUMS" | cut -d' ' -f1; }
baixar() {
    curl -fL --progress-bar -o "$TEMP/$1" "$BASE/$1"
    (cd "$TEMP" && grep " $1\$" SHA256SUMS | sha256sum --check --quiet)
}

mkdir -p "$DESTINO"
if [ "$(cat "$DESTINO/labd.sha256" 2>/dev/null || true)" != "$(hash_de labd-linux-x86_64)" ] || [ ! -x "$DESTINO/labd" ]; then
    echo "== Baixando o labd"
    baixar labd-linux-x86_64
    install -m 755 "$TEMP/labd-linux-x86_64" "$DESTINO/labd.novo"
    mv -f "$DESTINO/labd.novo" "$DESTINO/labd"
    hash_de labd-linux-x86_64 > "$DESTINO/labd.sha256"
fi

if [ "$(cat "$DESTINO/imagem.sha256" 2>/dev/null || true)" != "$(hash_de lab-debian.tar.gz)" ] ||
   [ -z "$(podman image ls --quiet "$IMAGEM" 2>/dev/null)" ]; then
    echo "== Baixando a imagem do laboratório (Debian 13)"
    baixar lab-debian.tar.gz
    podman load --quiet --input "$TEMP/lab-debian.tar.gz"
    hash_de lab-debian.tar.gz > "$DESTINO/imagem.sha256"
else
    echo "== A imagem do laboratório já está em dia"
fi

"$DESTINO/labd" lab limpar >/dev/null 2>&1 || true
"$DESTINO/labd" --diagnostico
echo "== labd e laboratório $VERSAO prontos"
