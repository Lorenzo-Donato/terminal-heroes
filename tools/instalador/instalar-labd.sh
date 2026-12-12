#!/usr/bin/env bash
# Instala ou atualiza a parte Linux do Terminal Heroes: o labd pronto e a imagem do laboratório
# (ADR 0012). O instalar.sh (Linux) e o instalar.ps1 (dentro do WSL, no Windows) chamam este script,
# que pode rodar quantas vezes quiser: só baixa o que mudou desde a última vez.
#
#   instalar-labd.sh <endereço do release> <versão> [SHA256SUMS já consultado]
#
# Não compila nada e não precisa de Godot, GCC, CMake ou Zig: tudo chega pronto do release, com o
# sha256 conferido contra o SHA256SUMS do mesmo release.
set -euo pipefail

BASE="$1"
VERSAO="$2"
DESTINO="$HOME/.local/share/terminal-heroes"
TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT

if [ "$(id -u)" = 0 ]; then
    echo "Rode com o seu usuário, não como root: o Podman do jogo precisa ser rootless." >&2
    exit 1
fi

faltam=()
if command -v apt-get >/dev/null && command -v dpkg-query >/dev/null; then
    for pacote in podman uidmap passt fuse-overlayfs curl ca-certificates; do
        dpkg-query -W -f='${Status}' "$pacote" 2>/dev/null | grep -q 'ok installed' || faltam+=("$pacote")
    done
elif ! command -v podman >/dev/null || ! command -v curl >/dev/null; then
    if command -v pacman >/dev/null; then
        echo 'Instale os pré-requisitos com sudo pacman -S --needed podman curl.' >&2
    else
        echo 'Instale o Podman e o curl pelo gerenciador de pacotes da sua distribuição e rode de novo.' >&2
    fi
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

if [ -n "${3:-}" ]; then
    cp "$3" "$TEMP/SHA256SUMS"
else
    curl -fsSL -o "$TEMP/SHA256SUMS" "$BASE/SHA256SUMS"
fi
hash_de() { awk -v arquivo="$1" '$2 == arquivo {print $1}' "$TEMP/SHA256SUMS"; }
baixar() {
    local nome="$1" hash
    hash="$(hash_de "$nome")"
    [[ "$hash" =~ ^[[:xdigit:]]{64}$ ]] || { echo "SHA256SUMS sem uma soma válida para $nome." >&2; exit 1; }
    curl -fL --progress-bar -o "$TEMP/$nome" "$BASE/$nome"
    (cd "$TEMP" && printf '%s  %s\n' "$hash" "$nome" | sha256sum --check --quiet)
}

IMAGEM=localhost/terminal-heroes/lab-debian:0.3 # releases v0.2.0 e v0.3.0
if [ -n "$(hash_de imagem-lab.txt)" ]; then
    baixar imagem-lab.txt
    IMAGEM="$(cat "$TEMP/imagem-lab.txt")"
fi
[[ "$IMAGEM" =~ ^localhost/terminal-heroes/lab-debian:[a-zA-Z0-9._-]+$ ]] ||
    { echo 'A release não informa uma tag válida para o laboratório.' >&2; exit 1; }

mkdir -p "$DESTINO"
hash_labd="$(hash_de labd-linux-x86_64)"
hash_imagem="$(hash_de lab-debian.tar.gz)"
if [ -n "${TH_FORCAR:-}" ] || [ "$(cat "$DESTINO/labd.sha256" 2>/dev/null || true)" != "$hash_labd" ] || [ ! -x "$DESTINO/labd" ]; then
    echo "== Baixando o labd"
    baixar labd-linux-x86_64
fi

id_imagem="$(podman image inspect --format '{{.Id}}' "$IMAGEM" 2>/dev/null || true)"
if [ -n "${TH_FORCAR:-}" ] || [ "$(cat "$DESTINO/imagem.sha256" 2>/dev/null || true)" != "$hash_imagem" ] ||
   [ -z "$id_imagem" ] || [ "$(cat "$DESTINO/imagem.id" 2>/dev/null || true)" != "$id_imagem" ]; then
    echo "== Baixando a imagem do laboratório"
    baixar lab-debian.tar.gz
fi

# Todos os downloads foram verificados antes de trocar o daemon ou a imagem em uso.
if [ -f "$TEMP/lab-debian.tar.gz" ]; then
    podman load --quiet --input "$TEMP/lab-debian.tar.gz"
    id_imagem="$(podman image inspect --format '{{.Id}}' "$IMAGEM")"
    printf '%s\n' "$hash_imagem" > "$DESTINO/imagem.sha256"
else
    echo "== A imagem do laboratório já está em dia"
fi
printf '%s\n' "$IMAGEM" > "$DESTINO/imagem.tag"
printf '%s\n' "$id_imagem" > "$DESTINO/imagem.id"

if [ -f "$TEMP/labd-linux-x86_64" ]; then
    install -m 755 "$TEMP/labd-linux-x86_64" "$DESTINO/labd.novo"
    mv -f "$DESTINO/labd.novo" "$DESTINO/labd"
    printf '%s\n' "$hash_labd" > "$DESTINO/labd.sha256"
fi
"$DESTINO/labd" --diagnostico
echo "== labd e laboratório $VERSAO prontos"
