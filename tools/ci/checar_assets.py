"""Confere referências dos manifestos e a origem dos imports da Godot."""
import json
from pathlib import Path
import sys


ASSETS = Path(__file__).resolve().parents[2] / "apps" / "godot" / "assets"
MANIFESTOS = ("objetos/objetos.json", "tiles/tilesets.json")


def referencias(dados):
    if isinstance(dados, dict):
        for campo, valor in dados.items():
            if campo == "arquivo":
                yield valor
            else:
                yield from referencias(valor)
    elif isinstance(dados, list):
        for valor in dados:
            yield from referencias(valor)


def checar_manifesto(manifesto):
    try:
        arquivos = list(referencias(json.loads(manifesto.read_text(encoding="utf-8"))))
    except (OSError, ValueError) as erro:
        return [f"{manifesto}: {erro}"]
    if not arquivos:
        return [f"{manifesto}: nenhuma referência a arquivo"]
    pasta = manifesto.parent.resolve()
    faltam = []
    for nome in arquivos:
        if not isinstance(nome, str) or not nome or Path(nome).is_absolute():
            faltam.append(f"{manifesto}: referência inválida {nome!r}")
            continue
        destino = (pasta / nome).resolve()
        if not destino.is_relative_to(pasta) or not destino.is_file():
            faltam.append(f"{manifesto}: referência inexistente ou fora da pasta: {nome!r}")
    return faltam


def main(assets):
    erros = [erro for nome in MANIFESTOS for erro in checar_manifesto(assets / nome)]
    erros.extend(
        f"{arquivo}: import sem arquivo de origem"
        for arquivo in sorted(assets.rglob("*.import"))
        if not arquivo.with_suffix("").is_file()
    )
    if erros:
        print("\n".join(erros), file=sys.stderr)
        return 1
    print("Manifestos e imports de assets íntegros")
    return 0


if __name__ == "__main__":
    pasta = Path(sys.argv[1]) if len(sys.argv) == 2 else ASSETS
    sys.exit(main(pasta))
