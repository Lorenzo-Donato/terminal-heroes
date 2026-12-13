#!/usr/bin/env bash
# Exercita o instalador com releases locais e um armazenamento Podman descartável.
set -euo pipefail

origem="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
teste="$(mktemp -d)"
trap 'rm -rf "$teste"' EXIT
export REAL_CURL
REAL_CURL="$(command -v curl)"
export HOME="$teste/home" REGISTRO="$teste/execucoes" RELEASES="$teste/releases"
export PATH="$teste/bin:$PATH"
export LC_ALL=C
export TH_BUILD_DIR="$teste/build-dev" TH_GODOT=godot
unset TH_VERSAO TH_BASE TH_FORCAR
mkdir -p "$HOME" "$teste/bin" "$RELEASES"/{dev-main,v1.2.3}

cat > "$teste/bin/id" <<'SH'
#!/usr/bin/env bash
echo 1000
SH
cat > "$teste/bin/dpkg-query" <<'SH'
#!/usr/bin/env bash
echo 'install ok installed'
SH
cat > "$teste/bin/curl" <<'SH'
#!/usr/bin/env bash
set -eu
url="${!#}"
echo "$url" >> "$REGISTRO"
[ ! -e "$HOME/sem-rede" ] || exit 6
case "$url" in
    */releases/latest) printf '{"tag_name":"v1.2.3"}\n' ;;
    *) exec "$REAL_CURL" "${@:1:$#-1}" "file://$RELEASES/${url#*/releases/download/}" ;;
esac
SH
cat > "$teste/bin/podman" <<'SH'
#!/usr/bin/env bash
set -eu
case "$1" in
    info) echo true ;;
    image)
        [ "$2" = inspect ] && [ "$5" = localhost/terminal-heroes/lab-debian:teste ]
        cat "$HOME/imagem" ;;
    load) cp "$4" "$HOME/imagem" ;;
    *) exit 1 ;;
esac
SH
chmod +x "$teste/bin/"*

montar_release() {
    local destino="$RELEASES/$1" revisao="$2" mensagem="$3"
    cp "$origem"/{instalar.sh,instalar-labd.sh} "$destino/"
    printf '%s\n' "$revisao" > "$destino/revisao.txt"
    printf '%s\n' localhost/terminal-heroes/lab-debian:teste > "$destino/imagem-lab.txt"
    echo 'id-imagem-preparada' > "$destino/lab-debian.tar.gz"
    printf '%s\n' '#!/usr/bin/env bash' '[ "$1" = --diagnostico ]' > "$destino/labd-linux-x86_64"
    printf '%s\n' '#!/usr/bin/env bash' "echo '$mensagem'" > "$destino/terminal-heroes.x86_64"
    (
        cd "$destino"
        python3 -m zipfile -c terminal-heroes-linux.zip terminal-heroes.x86_64
        sha256sum *.sh *.txt *.tar.gz labd-linux-x86_64 terminal-heroes-linux.zip > SHA256SUMS
    )
}

montar_release dev-main 0123456789012345678901234567890123456789 primeiro
montar_release v1.2.3 0123456789012345678901234567890123456789 estavel
bash "$origem/instalar.sh" --main
th="$HOME/.local/bin/th"
dados="$HOME/.local/share/terminal-heroes"
save="$HOME/.local/share/godot/app_userdata/Terminal Heroes/saves/slot.json"
checkpoint="$dados/checkpoints/campanha.json"
mkdir -p "$(dirname "$save")" "$(dirname "$checkpoint")"
echo save > "$save"
echo checkpoint > "$checkpoint"
[ "$("$th" versao)" = 'main@012345678901' ]

: > "$REGISTRO"
"$th" > "$teste/saida"
grep -qx primeiro "$teste/saida"
[ "$(wc -l < "$REGISTRO")" -eq 1 ]

echo incompleto > "$dados/jogo/terminal-heroes.x86_64"
"$th" > "$teste/saida"
grep -qx primeiro "$teste/saida"

montar_release dev-main 1234567890123456789012345678901234567890 segundo
: > "$REGISTRO"
"$th" > "$teste/saida"
grep -qx segundo "$teste/saida"
grep -q '/dev-main/terminal-heroes-linux.zip$' "$REGISTRO"
! grep -Eq '/(lab-debian.tar.gz|labd-linux-x86_64)$' "$REGISTRO"
[ "$("$th" versao)" = 'main@123456789012' ]

montar_release dev-main 2345678901234567890123456789012345678901 terceiro
echo 'download incompleto' >> "$RELEASES/dev-main/terminal-heroes-linux.zip"
if "$th" atualizar > "$teste/saida" 2>&1; then
    echo 'O instalador aceitou um ZIP com checksum inválido.' >&2
    exit 1
fi
grep -q 'FAILED' "$teste/saida"
[ "$("$th" jogar)" = segundo ]
[ "$("$th" versao)" = 'main@123456789012' ]

touch "$HOME/sem-rede"
"$th" > "$teste/saida"
grep -qx segundo "$teste/saida"
rm "$HOME/sem-rede"

montar_release dev-main 2345678901234567890123456789012345678901 terceiro
rm "$HOME/imagem"
: > "$REGISTRO"
"$th" atualizar
grep -q '/lab-debian.tar.gz$' "$REGISTRO"
[ "$("$th" jogar)" = terceiro ]

"$th" atualizar --stable
[ "$("$th" versao)" = v1.2.3 ]
[ "$("$th" jogar)" = estavel ]
[ "$(cat "$save")" = save ]
[ "$(cat "$checkpoint")" = checkpoint ]
echo 'Instalador Linux: atualização, cache, integridade e recuperação passaram.'

cat > "$teste/bin/cmake" <<'SH'
#!/usr/bin/env bash
set -eu
if [ "$1" = -S ]; then
    mkdir -p "$4/libs/labd"
    cat > "$4/libs/labd/labd" <<'LABD'
#!/usr/bin/env bash
set -eu
if [ "$1" = imagem ]; then
    echo construir >> "$REGISTRO"
    echo imagem-dev > "$HOME/imagem"
fi
LABD
    chmod +x "$4/libs/labd/labd"
fi
SH
cat > "$teste/bin/godot" <<'SH'
#!/usr/bin/env bash
set -eu
[ "$1" = --headless ] && [ "$4" = --import ]
echo importar >> "$REGISTRO"
mkdir -p "$3/.godot"
touch "$3/.godot/global_script_class_cache.cfg"
SH
cp "$teste/bin/id" "$teste/bin/zig"
chmod +x "$teste/bin/"*

remoto="$teste/remoto"
checkout="$teste/checkout"
git init -q -b main "$remoto"
git -C "$remoto" config user.name Teste
git -C "$remoto" config user.email teste@example.com
mkdir -p "$remoto"/{apps/godot,environments/lab-debian,libs/labd/src/laboratorio,tools/instalador}
cp "$origem/jogar-dev.sh" "$remoto/tools/instalador/"
printf 'build/\n.godot/\n' > "$remoto/.gitignore"
echo 'FROM debian' > "$remoto/environments/lab-debian/Containerfile"
echo 'imagemPadrao = "localhost/terminal-heroes/lab-debian:teste";' > "$remoto/libs/labd/src/laboratorio/laboratorio_podman.hpp"
echo '[application]' > "$remoto/apps/godot/project.godot"
git -C "$remoto" add .
git -C "$remoto" commit -qm 'base'
git clone -q "$remoto" "$checkout"
git -C "$remoto" commit --allow-empty -qm 'patch'

dev="$checkout/tools/instalador/jogar-dev.sh"
: > "$REGISTRO"
bash "$dev" --atualizar --preparar
[ "$(git -C "$checkout" rev-parse HEAD)" = "$(git -C "$remoto" rev-parse HEAD)" ]
[ "$(cat "$REGISTRO")" = $'construir\nimportar' ]

: > "$REGISTRO"
bash "$dev" --preparar
[ ! -s "$REGISTRO" ]

echo 'FROM debian:13' > "$checkout/environments/lab-debian/Containerfile"
if bash "$dev" --atualizar --preparar > "$teste/saida" 2>&1; then
    echo 'O atualizador avançou um checkout com alterações locais.' >&2
    exit 1
fi
grep -q 'alterações locais' "$teste/saida"
[ ! -s "$REGISTRO" ]
bash "$dev" --preparar
[ "$(cat "$REGISTRO")" = construir ]
echo 'Lançador do checkout: fast-forward, proteção das alterações locais e cache passaram.'
