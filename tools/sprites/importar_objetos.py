#!/usr/bin/env python3
"""Importa os objetos do PixelLab (alarmes, câmeras, computadores, portões, painel, cofres).

Uso:
    python3 tools/sprites/importar_objetos.py <pasta-objects> [--saida apps/godot/assets/objetos]

Cada .zip da exportação é um objeto de 48x48 em vista de cima baixa. O importador lê o zip sem
extrair, pega a vista de frente (south, ou a única vista que existir) e, quando houver, a
animação (o portão abrindo) como uma tira horizontal. O manifesto objetos.json diz, por objeto,
a categoria, o arquivo, onde ficam os pés (a linha mais baixa visível, para ordenar por Y e pôr a
colisão na base) e se ele colide, fica na parede ou é interativo.

Depende de Pillow.
"""
from __future__ import annotations

import argparse
import io
import json
import re
import sys
import zipfile
from pathlib import Path

from PIL import Image

QUADRO = 48

# Prefixo do nome do zip -> (categoria, como fica no mapa)
#   "chao": apoiado no chão, colide na base; "parede": preso na parede, sem colisão;
#   "porta": ocupa a abertura de uma parede e colide enquanto fechado.
CATEGORIAS = {
    "Small_red_rotating_emergency_a": ("alarme", "parede"),
    "Retro_industrial_CCTV_security": ("camera", "parede"),
    "Retro_industrial_computer_term": ("terminal", "chao"),
    "Beige_1990s_desktop_computer_w": ("crt", "chao"),
    "Use_this_style_as_a_reference": ("radio", "chao"),
    "Closed_reinforced_industrial_s": ("portao", "porta"),
    "Small_industrial_electronic_do": ("painel", "parede"),
    "Heavy_dark_gray_industrial_saf": ("cofre", "chao"),
}


# Escala de cada categoria na importação. Os quadros do PixelLab vêm todos em 48x48, então um
# alarme sai do tamanho de um cofre. A referência é o pinguim (cerca de 34 px de altura, ~1 m no
# jogo) e a célula de 32 px: alarme e painel com ~14 px, câmera com ~16 px (o mínimo que ainda se lê), rádio na altura da
# barriga do pinguim, CRT e terminal no peito, cofre quase da altura dele e o portão com a largura
# exata da porta (uma célula).
ESCALAS = {
    "alarme": 0.36,
    "painel": 0.4,
    "camera": 0.42,
    "radio": 0.5,
    "crt": 0.6,
    "cofre": 0.68,
    "terminal": 0.72,
    "portao": 0.75,
}


def reduzir(imagem: Image.Image, escala: float) -> Image.Image:
    """Reduz pixel art: média por área (BOX) e alfa binário, para as bordas continuarem nítidas."""
    if escala >= 1.0:
        return imagem
    lado = max(1, round(imagem.width * escala))
    menor = imagem.resize((lado, lado), Image.Resampling.BOX)
    alfa = menor.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
    menor.putalpha(alfa)
    return menor


class ErroObjetos(Exception):
    pass


def _ordem(caminho: Path) -> int:
    achado = re.search(r"\((\d+)\)\.zip$", caminho.name)
    return int(achado.group(1)) if achado else 0


def _abrir(zipe: zipfile.ZipFile, nome: str) -> Image.Image:
    imagem = Image.open(io.BytesIO(zipe.read(nome))).convert("RGBA")
    if imagem.size != (QUADRO, QUADRO):
        raise ErroObjetos(f"{nome}: esperava {QUADRO}x{QUADRO}, achei {imagem.size}")
    return imagem


def _vista(nomes: list[str]) -> str:
    vistas = [n for n in nomes if "/rotations/" in n and n.endswith(".png")]
    if not vistas:
        raise ErroObjetos("objeto sem vista em rotations/")
    frente = [n for n in vistas if n.endswith("/south.png")]
    return (frente or sorted(vistas))[0]


def _animacao(nomes: list[str]) -> list[str]:
    quadros = sorted(n for n in nomes if "/animations/" in n and n.endswith(".png"))
    if not quadros:
        return []
    # Com várias direções, fica a de frente (south) ou a primeira pasta.
    pastas = sorted({n.rsplit("/", 1)[0] for n in quadros})
    pasta = next((p for p in pastas if p.endswith("/south")), pastas[0])
    return [n for n in quadros if n.rsplit("/", 1)[0] == pasta]


def importar(origem: Path, saida: Path) -> dict:
    zips = sorted(origem.glob("*/*.zip"))
    if not zips:
        raise ErroObjetos(f"nenhum .zip em {origem}/*/")
    saida.mkdir(parents=True, exist_ok=True)
    grupos: dict[str, list[Path]] = {}
    for caminho in zips:
        prefixo = re.sub(r" \(\d+\)$", "", caminho.stem)
        if prefixo not in CATEGORIAS:
            raise ErroObjetos(f"objeto sem categoria: {caminho.name}")
        grupos.setdefault(prefixo, []).append(caminho)
    objetos = []
    for prefixo, caminhos in sorted(grupos.items(), key=lambda g: CATEGORIAS[g[0]][0]):
        categoria, lugar = CATEGORIAS[prefixo]
        escala = ESCALAS.get(categoria, 1.0)
        for n, caminho in enumerate(sorted(caminhos, key=_ordem)):
            ident = f"{categoria}-{n:02}"
            with zipfile.ZipFile(caminho) as zipe:
                nomes = zipe.namelist()
                vista = reduzir(_abrir(zipe, _vista(nomes)), escala)
                quadros = [reduzir(_abrir(zipe, q), escala) for q in _animacao(nomes)]
            lado = vista.width
            caixa = vista.getchannel("A").getbbox()
            if caixa is None:
                raise ErroObjetos(f"{caminho.name}: vista transparente")
            vista.save(saida / f"{ident}.png", optimize=True)
            item = {"id": ident, "categoria": categoria, "lugar": lugar, "arquivo": f"{ident}.png",
                    "quadro": lado, "base": caixa[3], "largura": caixa[2] - caixa[0], "altura": caixa[3] - caixa[1]}
            if quadros:
                tira = Image.new("RGBA", (lado * len(quadros), lado))
                for i, q in enumerate(quadros):
                    tira.paste(q, (i * lado, 0))
                tira.save(saida / f"{ident}-abrir.png", optimize=True)
                item["abrir"] = {"arquivo": f"{ident}-abrir.png", "quadros": len(quadros)}
            objetos.append(item)
    tudo = {"versao": 2, "objetos": objetos}
    (saida / "objetos.json").write_text(json.dumps(tudo, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    return tudo


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("origem", type=Path)
    parser.add_argument("--saida", type=Path, default=Path("apps/godot/assets/objetos"))
    args = parser.parse_args()
    try:
        tudo = importar(args.origem, args.saida)
    except ErroObjetos as erro:
        print(f"erro: {erro}", file=sys.stderr)
        return 1
    contagem: dict[str, int] = {}
    for o in tudo["objetos"]:
        contagem[o["categoria"]] = contagem.get(o["categoria"], 0) + 1
    print(", ".join(f"{c}: {n}" for c, n in contagem.items()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
