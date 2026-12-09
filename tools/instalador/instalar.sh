#!/usr/bin/env bash
# Instalador do Terminal Heroes para Linux. Instalar e atualizar são a mesma coisa: ele baixa o
# release mais novo do GitHub e só baixa o que mudou (o jogo, o labd e a imagem têm cada um o seu
# sha256 no SHA256SUMS do release). Para rodar direto da internet:
#
#   curl -fsSL https://github.com/Lorenzo-Donato/terminal-heroes/releases/latest/download/instalar.sh | bash
#
# Para uma versão específica: TH_VERSAO=v0.2.0 bash instalar.sh
set -euo pipefail

for programa in curl unzip sha256sum; do # o resto, o instalar-labd.sh confere
    command -v "$programa" >/dev/null || { echo "Falta o $programa. Instale com: sudo apt install $programa" >&2; exit 1; }
done

REPO="Lorenzo-Donato/terminal-heroes"
DESTINO="$HOME/.local/share/terminal-heroes"
TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT

if [ -n "${TH_BASE:-}" ]; then # um release local, para testar o instalador (file:///...)
    versao="${TH_VERSAO:-local}"
elif [ -n "${TH_VERSAO:-}" ]; then
    versao="$TH_VERSAO"
else
    versao="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -1)"
fi
[ -n "$versao" ] || { echo "Não achei nenhum release do Terminal Heroes." >&2; exit 1; }
base="${TH_BASE:-https://github.com/$REPO/releases/download/$versao}"

if [ "$(cat "$DESTINO/versao" 2>/dev/null || true)" = "$versao" ] && [ -z "${TH_FORCAR:-}" ]; then
    echo "O Terminal Heroes $versao já está instalado. (TH_FORCAR=1 reinstala.)"
    exit 0
fi

echo "== Terminal Heroes $versao"
for arquivo in SHA256SUMS instalar-labd.sh instalar.sh; do
    curl -fsSL -o "$TEMP/$arquivo" "$base/$arquivo"
done
(cd "$TEMP" && grep -E ' (instalar-labd.sh|instalar.sh)$' SHA256SUMS | sha256sum --check --quiet)

bash "$TEMP/instalar-labd.sh" "$base" "$versao"

hash_jogo="$(grep ' terminal-heroes-linux.zip$' "$TEMP/SHA256SUMS" | cut -d' ' -f1)"
if [ "$(cat "$DESTINO/jogo.sha256" 2>/dev/null || true)" != "$hash_jogo" ] || [ ! -x "$DESTINO/jogo/terminal-heroes.x86_64" ]; then
    echo "== Baixando o jogo"
    curl -fL --progress-bar -o "$TEMP/terminal-heroes-linux.zip" "$base/terminal-heroes-linux.zip"
    (cd "$TEMP" && grep ' terminal-heroes-linux.zip$' SHA256SUMS | sha256sum --check --quiet)
    rm -rf "$DESTINO/jogo.novo"
    unzip -q "$TEMP/terminal-heroes-linux.zip" -d "$DESTINO/jogo.novo"
    chmod +x "$DESTINO/jogo.novo/terminal-heroes.x86_64"
    rm -rf "$DESTINO/jogo"
    mv "$DESTINO/jogo.novo" "$DESTINO/jogo"
    echo "$hash_jogo" > "$DESTINO/jogo.sha256"
fi
install -m 755 "$TEMP/instalar.sh" "$DESTINO/instalar.sh" # o atalho "Atualizar" roda esta cópia

aplicativos="$HOME/.local/share/applications"
mkdir -p "$aplicativos"
cat > "$aplicativos/terminal-heroes.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Terminal Heroes
Comment=Every command is an adventure.
Exec=$DESTINO/jogo/terminal-heroes.x86_64
Terminal=false
Categories=Game;Education;
DESKTOP
cat > "$aplicativos/terminal-heroes-atualizar.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Atualizar Terminal Heroes
Exec=bash $DESTINO/instalar.sh
Terminal=true
Categories=Game;
DESKTOP
echo "$versao" > "$DESTINO/versao"
echo "== Pronto: Terminal Heroes $versao. Abra pelo menu de aplicativos ou por $DESTINO/jogo/terminal-heroes.x86_64"
