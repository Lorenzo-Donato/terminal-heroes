#!/usr/bin/env python3
"""Importa os pinguins exportados do PixelLab para a Godot (M3).

Uso:
    python3 tools/sprites/importar.py <pasta-da-exportação> [--saida apps/godot/assets/personagens]

A pasta da exportação tem uma subpasta por personagem (peng-000, ..., peng-npc), cada uma com o
.zip do personagem (que contém metadata.json). O zip é lido direto, sem extrair.

Cada personagem vira uma folha <id>.png com células de 64x64: 8 linhas (direções, na ordem de
DIRECOES) e 9 colunas (coluna 0 parado, colunas 1 a 8 a caminhada). O PixelLab muda o tamanho do
canvas conforme a direção (48 a 60 px), então cada quadro é colado com os pés numa mesma linha de
base (BASE_Y) e o canvas centrado em CENTRO_X: o pinguim não "pula" ao virar. Na caminhada, a
âncora é o ponto mais baixo de todos os quadros da direção, para manter o balanço natural dos passos.

Depende de Pillow (pip install pillow).
"""
from __future__ import annotations

import argparse
import io
import json
import sys
import zipfile
from pathlib import Path

from PIL import Image

DIRECOES = ("south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west")
QUADROS_CAMINHADA = 8
CELULA = 64
CENTRO_X = CELULA // 2
BASE_Y = CELULA - 4  # linha dos pés; sobra espaço para a sombra


class ErroImportacao(Exception):
    pass


def _abrir(zipe: zipfile.ZipFile, caminho: str) -> Image.Image:
    try:
        dados = zipe.read(caminho)
    except KeyError as erro:
        raise ErroImportacao(f"quadro ausente no zip: {caminho}") from erro
    return Image.open(io.BytesIO(dados)).convert("RGBA")


def _base(imagem: Image.Image) -> int:
    caixa = imagem.getchannel("A").getbbox()
    if caixa is None:
        raise ErroImportacao("quadro totalmente transparente")
    return caixa[3]


def _colar(folha: Image.Image, quadro: Image.Image, linha: int, coluna: int, base: int) -> None:
    x = coluna * CELULA + CENTRO_X - quadro.width // 2
    y = linha * CELULA + BASE_Y - base
    caixa = quadro.getchannel("A").getbbox()
    assert caixa is not None
    dentro = (x + caixa[0] >= coluna * CELULA and x + caixa[2] <= (coluna + 1) * CELULA
              and y + caixa[1] >= linha * CELULA and y + caixa[3] <= (linha + 1) * CELULA)
    if not dentro:
        raise ErroImportacao(f"quadro não cabe na célula {CELULA}x{CELULA} (linha {linha}, coluna {coluna})")
    folha.alpha_composite(quadro, (x, y))


def _zip_do_personagem(pasta: Path) -> zipfile.ZipFile:
    for caminho in sorted(pasta.glob("*.zip")):
        zipe = zipfile.ZipFile(caminho)
        if "metadata.json" in zipe.namelist():
            return zipe
        zipe.close()
    raise ErroImportacao(f"{pasta.name}: nenhum zip com metadata.json")


def montar_folha(zipe: zipfile.ZipFile) -> Image.Image:
    """Monta a folha 9x8 de um personagem a partir do zip do PixelLab."""
    estado = json.loads(zipe.read("metadata.json"))["states"][0]
    quadros = estado["frames"]
    animacoes = quadros.get("animations", {})
    caminhada = next((valor for nome, valor in animacoes.items() if nome.lower() == "walking"), None)
    if caminhada is None and len(animacoes) == 1:
        caminhada = next(iter(animacoes.values()))
    if caminhada is None:
        raise ErroImportacao(f"esperava uma animação de caminhada, achei {sorted(animacoes)}")
    folha = Image.new("RGBA", (CELULA * (1 + QUADROS_CAMINHADA), CELULA * len(DIRECOES)), (0, 0, 0, 0))
    for linha, direcao in enumerate(DIRECOES):
        parado = _abrir(zipe, quadros["rotations"][direcao])
        _colar(folha, parado, linha, 0, _base(parado))
        passos = [_abrir(zipe, caminho) for caminho in caminhada.get(direcao, [])]
        if len(passos) != QUADROS_CAMINHADA:
            raise ErroImportacao(f"{direcao}: esperava {QUADROS_CAMINHADA} quadros, achei {len(passos)}")
        base = max(_base(p) for p in passos)
        for coluna, passo in enumerate(passos, start=1):
            _colar(folha, passo, linha, coluna, base)
    return folha


def importar(origem: Path, saida: Path) -> list[str]:
    pastas = sorted(p for p in origem.iterdir() if p.is_dir() and p.name.startswith("peng-"))
    if not pastas:
        raise ErroImportacao(f"nenhuma pasta peng-* em {origem}")
    saida.mkdir(parents=True, exist_ok=True)
    nomes = []
    for pasta in pastas:
        with _zip_do_personagem(pasta) as zipe:
            folha = montar_folha(zipe)
        folha.save(saida / f"{pasta.name}.png", optimize=True)
        nomes.append(pasta.name)
    return nomes


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("origem", type=Path)
    parser.add_argument("--saida", type=Path, default=Path("apps/godot/assets/personagens"))
    args = parser.parse_args()
    try:
        nomes = importar(args.origem, args.saida)
    except ErroImportacao as erro:
        print(f"erro: {erro}", file=sys.stderr)
        return 1
    print(f"{len(nomes)} personagens em {args.saida}: {', '.join(nomes)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
