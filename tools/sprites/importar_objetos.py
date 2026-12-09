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

QUADRO_MINIMO = 8
QUADRO_MAXIMO = 128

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


# Quadro final de cada categoria no jogo, em pixels (quadrado). A referência é o pinguim: quadro
# de 64 px com ~34 px de altura visível (~1 m no jogo), e a célula do mapa, de 32 px.
#
# Para um objeto sair nítido, gere-o no PixelLab já com este quadro: o importador usa a imagem como
# veio. Um quadro com o dobro do tamanho é reduzido de forma exata 2:1 (cada bloco 2x2 vira a cor
# mais frequente), também sem borrar. Qualquer outro tamanho cai numa redução fracionária, que
# borra um pouco; o importador avisa quais objetos estão nesse caso para serem gerados de novo.
TAMANHOS = {
    "alarme": 24,    # giroflex: ~20 px visíveis, no alto da parede
    "painel": 24,    # teclado de acesso ao lado da porta: ~18 px
    "camera": 24,    # câmera de segurança: ~20 px
    "radio": 24,     # rádio de campo: ~20 px, na barriga do pinguim
    "crt": 48,       # PC bege com monitor: ~36 px, quase da altura do pinguim (gerado em 48)
    "cofre": 32,     # cofre pesado: ~30 px, quase da altura do pinguim
    "terminal": 48,  # console industrial: ~40 px, um pouco mais alto que o pinguim (gerado em 48)
    "portao": 34,    # portão: a porta inteira (32 px) e 1 px de batente de cada lado
}


def _cor_do_bloco(pixels: list[tuple[int, int, int, int]]) -> tuple[int, int, int, int]:
    """A cor que mais aparece entre os pixels opacos do bloco; no empate, a mais escura (contorno)."""
    opacos = [p for p in pixels if p[3] >= 128]
    if len(opacos) * 2 < len(pixels):
        return (0, 0, 0, 0)
    contagem: dict[tuple[int, int, int, int], int] = {}
    for p in opacos:
        cor = (p[0], p[1], p[2], 255)
        contagem[cor] = contagem.get(cor, 0) + 1
    return max(contagem, key=lambda c: (contagem[c], -(c[0] + c[1] + c[2])))


def reduzir_metade(imagem: Image.Image) -> Image.Image:
    """Redução exata 2:1 de pixel art, sem misturar cores."""
    largura, altura = imagem.width // 2, imagem.height // 2
    menor = Image.new("RGBA", (largura, altura))
    origem = imagem.load()
    destino = menor.load()
    for y in range(altura):
        for x in range(largura):
            bloco = [origem[2 * x + dx, 2 * y + dy] for dy in (0, 1) for dx in (0, 1)]
            destino[x, y] = _cor_do_bloco(bloco)
    return menor


def ajustar(imagem: Image.Image, lado: int) -> tuple[Image.Image, str]:
    """Leva um quadro quadrado ao lado final. Devolve a imagem e como foi: "original", "metade"
    (exata 2:1) ou "fracao" (média por área com alfa binário, que borra um pouco)."""
    if imagem.width == lado:
        return imagem, "original"
    if imagem.width == 2 * lado:
        return reduzir_metade(imagem), "metade"
    menor = imagem.resize((lado, lado), Image.Resampling.BOX)
    menor.putalpha(menor.getchannel("A").point(lambda a: 255 if a >= 128 else 0))
    return menor, "fracao"


class ErroObjetos(Exception):
    pass


def _ordem(caminho: Path) -> int:
    achado = re.search(r"\((\d+)\)\.zip$", caminho.name)
    return int(achado.group(1)) if achado else 0


def _abrir(zipe: zipfile.ZipFile, nome: str) -> Image.Image:
    imagem = Image.open(io.BytesIO(zipe.read(nome))).convert("RGBA")
    if imagem.width != imagem.height or not QUADRO_MINIMO <= imagem.width <= QUADRO_MAXIMO:
        raise ErroObjetos(f"{nome}: esperava um quadro quadrado de {QUADRO_MINIMO} a {QUADRO_MAXIMO} px, achei {imagem.size}")
    return imagem


def _vista(nomes: list[str]) -> str:
    vistas = [n for n in nomes if "/rotations/" in n and n.endswith(".png")]
    if not vistas:
        raise ErroObjetos("objeto sem vista em rotations/")
    frente = [n for n in vistas if n.endswith("/south.png")]
    return (frente or sorted(vistas))[0]


def _lateral(nomes: list[str]) -> str | None:
    """A vista de lado (east), para um portão numa parede vertical."""
    lado = [n for n in nomes if "/rotations/" in n and n.endswith("/east.png")]
    return lado[0] if lado else None


def _animacao(nomes: list[str]) -> list[str]:
    quadros = sorted(n for n in nomes if "/animations/" in n and n.endswith(".png"))
    if not quadros:
        return []
    # Com várias direções, fica a de frente (south) ou a primeira pasta.
    pastas = sorted({n.rsplit("/", 1)[0] for n in quadros})
    pasta = next((p for p in pastas if p.endswith("/south")), pastas[0])
    return [n for n in quadros if n.rsplit("/", 1)[0] == pasta]


def _objetos_do_zip(zipe: zipfile.ZipFile) -> dict[str, list[str]]:
    """Objetos dentro de um zip, pela pasta de cada um: um zip de objeto único traz
    `<Nome>/rotations/...`; um lote do PixelLab traz `objects/<Nome>_<n>/rotations/...`."""
    pastas: dict[str, list[str]] = {}
    for nome in zipe.namelist():
        partes = nome.split("/")
        if partes[0] == "objects" and len(partes) > 2:
            pasta = partes[1]
        elif len(partes) > 1:
            pasta = partes[0]
        else:
            continue
        pastas.setdefault(pasta, []).append(nome)
    return pastas


def _sufixo(pasta: str) -> int:
    achado = re.search(r"_(\d+)$", pasta)
    return int(achado.group(1)) if achado else 1


def importar(origem: Path, saida: Path) -> dict:
    zips = sorted(origem.glob("*/*.zip"), key=lambda c: (c.parent.name, _ordem(c), c.name))
    if not zips:
        raise ErroObjetos(f"nenhum .zip em {origem}/*/")
    saida.mkdir(parents=True, exist_ok=True)
    for velho in list(saida.glob("*.png")) + list(saida.glob("objetos.json")):
        velho.unlink()  # a pasta do jogo é sempre o espelho da origem
    grupos: dict[str, list[tuple[Path, list[str]]]] = {}
    vistos: set[tuple[str, bytes]] = set()
    for caminho in zips:
        with zipfile.ZipFile(caminho) as zipe:
            pastas = _objetos_do_zip(zipe)
            for pasta in sorted(pastas, key=_sufixo):
                prefixo = re.sub(r"_\d+$", "", pasta)
                if prefixo not in CATEGORIAS:  # zip de objeto único: vale o nome do zip
                    prefixo = re.sub(r" \(\d+\)$", "", caminho.stem)
                if prefixo not in CATEGORIAS:
                    raise ErroObjetos(f"objeto sem categoria: {pasta} em {caminho.name}")
                nomes = pastas[pasta]
                assinatura = (prefixo, zipe.read(_vista(nomes)))
                if assinatura in vistos:
                    continue  # o mesmo objeto em dois lotes
                vistos.add(assinatura)
                grupos.setdefault(prefixo, []).append((caminho, nomes))
    objetos = []
    for prefixo, caminhos in sorted(grupos.items(), key=lambda g: CATEGORIAS[g[0]][0]):
        categoria, lugar = CATEGORIAS[prefixo]
        lado = TAMANHOS[categoria]
        for n, (caminho, nomes) in enumerate(caminhos):
            ident = f"{categoria}-{n:02}"
            with zipfile.ZipFile(caminho) as zipe:
                vista, ajuste = ajustar(_abrir(zipe, _vista(nomes)), lado)
                quadros = [ajustar(_abrir(zipe, q), lado)[0] for q in _animacao(nomes)]
                lateral = _lateral(nomes) if lugar == "porta" else None
                vista_lado = ajustar(_abrir(zipe, lateral), lado)[0] if lateral else None
            caixa = vista.getchannel("A").getbbox()
            if caixa is None:
                raise ErroObjetos(f"{caminho.name}: vista transparente")
            vista.save(saida / f"{ident}.png", optimize=True)
            item = {"id": ident, "categoria": categoria, "lugar": lugar, "arquivo": f"{ident}.png",
                    "quadro": lado, "ajuste": ajuste, "base": caixa[3], "largura": caixa[2] - caixa[0], "altura": caixa[3] - caixa[1]}
            if vista_lado is not None and (caixa_lado := vista_lado.getchannel("A").getbbox()):
                vista_lado.save(saida / f"{ident}-lado.png", optimize=True)
                item["lado"] = {"arquivo": f"{ident}-lado.png", "base": caixa_lado[3]}
            if quadros:
                tira = Image.new("RGBA", (lado * len(quadros), lado))
                for i, q in enumerate(quadros):
                    tira.paste(q, (i * lado, 0))
                tira.save(saida / f"{ident}-abrir.png", optimize=True)
                item["abrir"] = {"arquivo": f"{ident}-abrir.png", "quadros": len(quadros)}
            objetos.append(item)
    tudo = {"versao": 3, "objetos": objetos}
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
    borrados: dict[str, int] = {}
    for o in tudo["objetos"]:
        if o["ajuste"] == "fracao":
            borrados[o["categoria"]] = borrados.get(o["categoria"], 0) + 1
    for categoria, n in borrados.items():
        lado = TAMANHOS[categoria]
        print(f"aviso: {n} {categoria} com redução fracionária; gere em {lado}x{lado} (ou {2 * lado}x{2 * lado}) para ficar nítido")
    return 0


if __name__ == "__main__":
    sys.exit(main())
