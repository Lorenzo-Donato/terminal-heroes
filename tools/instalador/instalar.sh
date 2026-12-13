#!/usr/bin/env bash
# Instala um pacote pronto do GitHub ou atualiza a instalação atual (ADR 0012).
set -euo pipefail

REPO=Lorenzo-Donato/terminal-heroes
DESTINO="$HOME/.local/share/terminal-heroes"
JOGO="$DESTINO/jogo/terminal-heroes.x86_64"

falhar() { echo "$*" >&2; exit 1; }
jogar() {
    [ -x "$JOGO" ] || falhar 'Instale o Terminal Heroes primeiro.'
    exec env -u DRI_PRIME "$JOGO"
}
modo=atualizar
if [ "${0##*/}" = th ] && [ "$#" -eq 0 ]; then modo=atualizar-e-jogar; fi
case "${1:-}" in
    atualizar) shift ;;
    jogar) jogar ;;
    versao) cat "$DESTINO/versao" ; exit ;;
    --ajuda|-h)
        echo 'Uso: th [atualizar [--stable|--main] | jogar | versao]'
        exit 0
        ;;
esac

canal="$(cat "$DESTINO/canal" 2>/dev/null || echo stable)"
case "${1:-}" in
    --main) canal=main ;;
    --stable) canal=stable ;;
    '') ;;
    *) falhar 'Use --main ou --stable para selecionar o canal.' ;;
esac
[ "$#" -le 1 ] || falhar 'Veja o uso com --ajuda.'
[ "$(id -u)" != 0 ] || falhar 'Rode com seu usuário para usar o Podman rootless.'
for programa in curl sha256sum flock; do
    command -v "$programa" >/dev/null || falhar "Falta $programa. Instale-o pelo gerenciador de pacotes da sua distribuição."
done

mkdir -p "$DESTINO"
exec 9>"$DESTINO/atualizacao.lock"
flock 9
TEMP="$(mktemp -d "$DESTINO/.atualizacao.XXXXXXXX")"
limpar() { rm -rf "$TEMP"; }
trap limpar EXIT

finalizar() {
    limpar
    trap - EXIT
    exec 9>&-
    if [ "$modo" = atualizar-e-jogar ]; then jogar; fi
    exit 0
}
sem_release() {
    if [ "$modo" = atualizar-e-jogar ] && [ -x "$JOGO" ]; then
        echo 'Não consegui consultar a atualização. Abrindo a versão instalada.' >&2
        finalizar
    fi
    falhar 'Não consegui consultar a release. Confira a internet e se o canal já foi publicado.'
}

if [ -n "${TH_BASE:-}" ]; then
    versao="${TH_VERSAO:-local}"
elif [ -n "${TH_VERSAO:-}" ]; then
    versao="$TH_VERSAO"
elif [ "$canal" = main ]; then
    versao=dev-main
else
    metadados="$(curl -fsSL --connect-timeout 5 --max-time 15 "https://api.github.com/repos/$REPO/releases/latest")" || sem_release
    versao="$(sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' <<< "$metadados")"
fi
[ -n "$versao" ] || sem_release
base="${TH_BASE:-https://github.com/$REPO/releases/download/$versao}"
curl -fsSL --connect-timeout 5 --max-time 15 -o "$TEMP/SHA256SUMS" "$base/SHA256SUMS" || sem_release

hash_de() { awk -v arquivo="$1" '$2 == arquivo {print $1}' "$TEMP/SHA256SUMS"; }
baixar() {
    local nome="$1" hash
    hash="$(hash_de "$nome")"
    [[ "$hash" =~ ^[[:xdigit:]]{64}$ ]] || falhar "SHA256SUMS sem uma soma válida para $nome."
    curl -fL --progress-bar -o "$TEMP/$nome" "$base/$nome"
    (cd "$TEMP" && printf '%s  %s\n' "$hash" "$nome" | sha256sum --check --quiet)
}

assinatura="$versao/$(sha256sum < "$TEMP/SHA256SUMS")"
integro=false
if [ -x "$JOGO" ] && [ "$(sha256sum < "$JOGO")" = "$(cat "$DESTINO/executavel.sha256" 2>/dev/null || true)" ]; then
    integro=true
fi
imagem="$(cat "$DESTINO/imagem.tag" 2>/dev/null || true)"
imagem_id="$(podman image inspect --format '{{.Id}}' "$imagem" 2>/dev/null || true)"
if [ -z "${TH_FORCAR:-}" ] && [ "$assinatura/$canal" = "$(cat "$DESTINO/release" 2>/dev/null || true)" ] &&
   [ "$integro" = true ] && [ -x "$DESTINO/labd" ] && [ -n "$imagem_id" ] &&
   [ "$imagem_id" = "$(cat "$DESTINO/imagem.id" 2>/dev/null || true)" ]; then
    echo "== Terminal Heroes $(cat "$DESTINO/versao") já está em dia."
    finalizar
fi

revisao="$versao"
if [ "$versao" = dev-main ]; then
    baixar revisao.txt
    commit="$(cat "$TEMP/revisao.txt")"
    [[ "$commit" =~ ^[[:xdigit:]]{40}$ ]] || falhar 'A release da main está sem uma revisão válida.'
    revisao="main@${commit:0:12}"
fi
echo "== Terminal Heroes $revisao"
baixar instalar-labd.sh
baixar instalar.sh

hash_jogo="$(hash_de terminal-heroes-linux.zip)"
if [ -n "${TH_FORCAR:-}" ] || [ "$(cat "$DESTINO/jogo.sha256" 2>/dev/null || true)" != "$hash_jogo" ] || [ "$integro" = false ]; then
    echo '== Baixando o jogo'
    baixar terminal-heroes-linux.zip
    if command -v unzip >/dev/null; then
        unzip -p "$TEMP/terminal-heroes-linux.zip" terminal-heroes.x86_64 > "$TEMP/jogo"
    elif command -v python3 >/dev/null; then
        python3 - "$TEMP/terminal-heroes-linux.zip" > "$TEMP/jogo" <<'PY'
import shutil
import sys
import zipfile

with zipfile.ZipFile(sys.argv[1]) as pacote, pacote.open("terminal-heroes.x86_64") as jogo:
    shutil.copyfileobj(jogo, sys.stdout.buffer)
PY
    else
        falhar 'Instale unzip ou python3 para extrair o jogo.'
    fi
    [ -s "$TEMP/jogo" ] || falhar 'O executável do pacote está vazio.'
    chmod +x "$TEMP/jogo"
fi

bash "$TEMP/instalar-labd.sh" "$base" "$versao" "$TEMP/SHA256SUMS"

if [ -z "$(hash_de imagem-lab.txt)" ]; then
    imagem=localhost/terminal-heroes/lab-debian:0.3
    imagem_id="$(podman image inspect --format '{{.Id}}' "$imagem")"
    printf '%s\n' "$imagem" > "$DESTINO/imagem.tag"
    printf '%s\n' "$imagem_id" > "$DESTINO/imagem.id"
fi
if [ -x "$TEMP/jogo" ]; then
    mkdir -p "$DESTINO/jogo"
    mv -f "$TEMP/jogo" "$JOGO"
    sha256sum < "$JOGO" > "$DESTINO/executavel.sha256"
    printf '%s\n' "$hash_jogo" > "$DESTINO/jogo.sha256"
fi
# Conserve o atualizador instalado quando o pacote for anterior ao comando th.
if [ -n "$(hash_de imagem-lab.txt)" ] || [ ! -x "$DESTINO/instalar.sh" ]; then
    chmod +x "$TEMP/instalar.sh"
    mv -f "$TEMP/instalar.sh" "$DESTINO/instalar.sh"
fi

aplicativos="$HOME/.local/share/applications"
bin="$HOME/.local/bin"
mkdir -p "$aplicativos" "$bin"
if [ ! -e "$bin/th" ] && [ ! -L "$bin/th" ]; then ln -s "$DESTINO/instalar.sh" "$bin/th"; fi

cat > "$aplicativos/terminal-heroes.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Terminal Heroes
Comment=Every command is an adventure.
Exec="$JOGO"
Terminal=false
Categories=Game;Education;
DESKTOP
cat > "$aplicativos/terminal-heroes-atualizar.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Atualizar Terminal Heroes
Exec="$DESTINO/instalar.sh"
Terminal=true
Categories=Game;
DESKTOP

printf '%s\n' "$canal" > "$DESTINO/canal"
printf '%s\n' "$revisao" > "$DESTINO/versao"
printf '%s/%s\n' "$assinatura" "$canal" > "$DESTINO/release"
echo "== Pronto: Terminal Heroes $revisao. Use th ou abra pelo menu de aplicativos."
finalizar
