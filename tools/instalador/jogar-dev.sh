#!/usr/bin/env bash
# Compila e abre o checkout atual. Use --atualizar para avançar a main antes de jogar.
set -euo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$raiz"

falhar() { echo "$*" >&2; exit 1; }
if [ "$(id -u)" = 0 ]; then
    falhar "Rode com seu usuário para manter o laboratório no Podman rootless."
fi

case "${1:-}" in
    --ajuda|-h)
        echo 'Uso: jogar-dev.sh [--atualizar] [--preparar] [-- opções da Godot]'
        exit 0
        ;;
    --atualizar)
        shift
        [ "$(git branch --show-current)" = main ] || falhar 'Troque para main para atualizar. Para testar esta branch, omita --atualizar.'
        [ -z "$(git status --porcelain --untracked-files=no)" ] || falhar 'Guarde suas alterações locais antes de atualizar.'
        git fetch origin refs/heads/main
        git merge-base --is-ancestor HEAD FETCH_HEAD ||
            falhar 'A main local tem commits próprios. Resolva a divergência antes de atualizar.'
        git merge --ff-only FETCH_HEAD
        exec bash "$raiz/tools/instalador/jogar-dev.sh" "$@"
        ;;
esac
somente_preparar=false
if [ "${1:-}" = --preparar ]; then
    somente_preparar=true
    shift
fi
if [ "${1:-}" = -- ]; then shift; fi

godot="${TH_GODOT:-godot}"
if [ -z "${TH_GODOT:-}" ] && ! command -v godot >/dev/null; then godot=godot4; fi
for programa in "$godot" cmake podman; do
    command -v "$programa" >/dev/null || falhar "Falta $programa. Veja os pré-requisitos da versão de desenvolvimento no README."
done
if ! command -v zig >/dev/null; then
    export PATH="$PATH:$HOME/.local/bin:$HOME/.cache/terminal-heroes/bin"
fi
command -v zig >/dev/null || falhar 'O build da Ghostty precisa de Zig 0.17.1. Instale-o e coloque zig no PATH.'
[ "$(podman info --format '{{.Host.Security.Rootless}}')" = true ] ||
    falhar 'O Podman precisa estar em modo rootless. Confira /etc/subuid e /etc/subgid.'

build="${TH_BUILD_DIR:-$raiz/build}"
mkdir -p "$build"
build="$(cd "$build" && pwd)"
labd="$build/libs/labd/labd"
cmake -S "$raiz" -B "$build" -DTH_GHOSTTY=ON
cmake --build "$build" --parallel --target labd

contexto="$raiz/environments/lab-debian"
imagem="$(sed -n 's/.*imagemPadrao = "\(.*\)";/\1/p' libs/labd/src/laboratorio/laboratorio_podman.hpp)"
[ -n "$imagem" ] || falhar 'Não encontrei a tag da imagem usada pelo labd.'
receita="$(cd "$contexto" && find . -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum)"
imagem_id="$(podman image inspect --format '{{.Id}}' "$imagem" 2>/dev/null || true)"
if [ -z "$imagem_id" ] || [ "$(cat "$build/imagem-dev" 2>/dev/null || true)" != "$imagem_id $receita" ]; then
    "$labd" imagem construir "$contexto"
    imagem_id="$(podman image inspect --format '{{.Id}}' "$imagem")"
    printf '%s %s\n' "$imagem_id" "$receita" > "$build/imagem-dev"
fi
"$labd" --diagnostico

projeto="$raiz/apps/godot"
marca="$projeto/.godot/terminal-heroes-importado"
if [ ! -f "$marca" ] || [ ! -f "$projeto/.godot/global_script_class_cache.cfg" ] ||
    [ -n "$(find "$projeto" -path "$projeto/.godot" -prune -o -newer "$marca" -print -quit)" ]; then
    "$godot" --headless --path "$projeto" --import
    touch "$marca"
fi

echo "== Terminal Heroes ($(git rev-parse --short HEAD))"
if ! "$somente_preparar"; then
    exec env -u DRI_PRIME TH_LABD="$labd" "$godot" --path "$projeto" "$@"
fi
