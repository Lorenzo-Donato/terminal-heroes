#!/usr/bin/env bash
# Prepara o terminal do jogo dentro do WSL (Ubuntu/Debian): instala as dependências, compila o
# labd e constrói a imagem do laboratório. Pode rodar de novo quando quiser (por exemplo, depois
# de atualizar o repositório). Chame por tools/windows/preparar.cmd, ou direto no WSL.
#
# O build fica no disco do Linux (~/.cache), bem mais rápido que /mnt/c. O labd pronto vai para
# ~/.local/share/terminal-heroes/labd, que é onde a Godot do Windows o procura.
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CACHE="$HOME/.cache/terminal-heroes"
DESTINO="$HOME/.local/share/terminal-heroes"
ZIG_VERSAO=0.17.1

if [ "$(id -u)" = 0 ]; then
    echo "Rode com o seu usuário, não como root: o Podman do jogo precisa ser rootless (ADR 0005)." >&2
    exit 1
fi

faltam=()
for pacote in podman uidmap passt fuse-overlayfs cmake g++ make git python3-venv ca-certificates; do
    dpkg-query -W -f='${Status}' "$pacote" 2>/dev/null | grep -q 'ok installed' || faltam+=("$pacote")
done
if [ "${#faltam[@]}" -gt 0 ]; then
    echo "== Instalando no WSL: ${faltam[*]} (o sudo vai pedir a sua senha do Linux)"
    # Um espelho do Ubuntu no meio de uma sincronização faz o update falhar por alguns minutos. Os
    # índices que já estão aqui continuam assinados e válidos, então a instalação segue com eles.
    sudo apt-get -o Acquire::Retries=3 update || { sleep 15; sudo apt-get update; } ||
        echo "aviso: a lista de pacotes não atualizou por completo; seguindo com a que já existe" >&2
    sudo apt-get -o Acquire::Retries=3 install -y "${faltam[@]}"
fi

echo "== Conferindo o Podman sem root"
if [ "$(podman info --format '{{.Host.Security.Rootless}}')" != true ]; then
    echo "O Podman não está em modo rootless." >&2
    exit 1
fi

echo "== Zig $ZIG_VERSAO (compila a libghostty-vt)"
mkdir -p "$CACHE" "$DESTINO"
[ -x "$CACHE/venv/bin/python" ] || python3 -m venv "$CACHE/venv"
"$CACHE/venv/bin/python" -m pip install --quiet "ziglang==$ZIG_VERSAO"
mkdir -p "$CACHE/bin"
ln -sf "$("$CACHE/venv/bin/python" -c 'import os, ziglang; print(os.path.dirname(ziglang.__file__))')/zig" "$CACHE/bin/zig"
export PATH="$CACHE/bin:/usr/local/bin:/usr/bin:/bin"

echo "== Compilando o labd (a primeira vez demora alguns minutos)"
cmake -S "$RAIZ" -B "$CACHE/build" -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DTH_GHOSTTY=ON
cmake --build "$CACHE/build" --parallel --target labd
install -m 755 "$CACHE/build/libs/labd/labd" "$DESTINO/labd"

echo "== Construindo a imagem do laboratório"
"$DESTINO/labd" imagem construir "$RAIZ/environments/lab-debian"

"$DESTINO/labd" --diagnostico
echo "== Pronto. Abra o jogo e use o CRT."
