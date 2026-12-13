#!/usr/bin/env python3
"""Importa os tilesets do PixelLab para a Godot (gerenciador de tiles, M3).

Uso:
    python3 tools/tiles/importar_tiles.py <pasta-tilemap> [--saida apps/godot/assets/tiles]

Cada subpasta de <pasta-tilemap> é um tileset do PixelLab com dois terrenos: o "baixo" (fora do
contorno) e o "alto" (dentro). O PixelLab exporta três folhas; usamos duas:

- *-godot-*.png: modelo "3x3 mínimo" da Godot, 12x4 peças de 32 px (47 combinações de vizinhos
  mais uma peça só de terreno baixo). É a fonte do mapa do jogo.
- *-wang-*.png: Wang de 2 cantos, 16 peças de 16 px (mais variações). Vai para o manifesto como
  alternativa para detalhes em 16 px.

O que o importador faz para tirar o melhor das peças:

1. Lê o modelo pela posição (GODOT_LAYOUT, decifrado da folha da água, onde o terreno alto é
   escuro e o baixo é claro, então cada vizinho aparece sem ambiguidade).
2. Monta por quadrantes as combinações que a folha não traz (126 e 219): cada quadrante de uma
   peça depende só das duas arestas e do canto dele, então dá para recortar quadrantes de outras
   peças.
3. Gera variações das peças lisas (alto cheio e baixo vazio) girando e espelhando, sem repetir
   imagens iguais. As bordas não giram: o contorno tem luz e sombra de um lado só.
4. Grava uma folha por tileset (8 colunas de 32 px) e um manifesto (tilesets.json) com a máscara
   de cada peça, as variações e o significado de cada terreno (chão, parede ou água), que é o que
   decide a colisão.

Máscara de vizinhos (8 bits): NO=1, N=2, NE=4, O=8, L=16, SO=32, S=64, SE=128. Um canto só conta
quando as duas arestas dele estão ligadas (regra do blob de 47).

Depende de Pillow.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image

PECA = 32
PECA_WANG = 16
COLUNAS = 8
MAX_VARIACOES = 8

NO, N, NE, O, L, SO, S, SE = 1, 2, 4, 8, 16, 32, 64, 128

# Máscara de cada peça do modelo 3x3 mínimo da Godot, por (coluna, linha). -1 é a peça só de
# terreno baixo. 255 aparece três vezes: são variações do alto cheio.
GODOT_LAYOUT: dict[tuple[int, int], int] = {}
_LINHAS = [
    [64, 80, 88, 72, 91, 216, 120, 94, 208, 250, 248, 104],
    [66, 82, 90, 74, 210, 254, 251, 106, 214, 255, -1, 123],
    [2, 18, 26, 10, 86, 223, 127, 75, 222, 255, 255, 107],
    [0, 16, 24, 8, 122, 30, 27, 218, 22, 31, 95, 11],
]
for _r, _linha in enumerate(_LINHAS):
    for _c, _m in enumerate(_linha):
        GODOT_LAYOUT[(_c, _r)] = _m

# Wang de 2 cantos: NO=1, NE=2, SO=4, SE=8 (canto no terreno alto), lido nos pixels dos vértices
# da folha da água. 0 aparece duas vezes (variação do baixo liso).
WANG_LAYOUT: dict[tuple[int, int], int] = {}
for _r, _linha in enumerate([[7, 3, 11, 8, 4], [5, 0, 10, 2, 1], [13, 12, 14, 6, 9], [0, 15]]):
    for _c, _m in enumerate(_linha):
        WANG_LAYOUT[(_c, _r)] = _m

# O que cada terreno é no jogo. "parede" e "agua" colidem; "chao" não. Decidido olhando as peças
# (docs/assets/tiles.md): em quase todos o terreno alto é um bloco elevado com contorno, que vira
# parede; na água, o alto é o mar escuro e o baixo é o gelo da beira.
SEMANTICA = {
    "taberna": ("tábuas", "chao", "madeira elevada", "parede"),
    "mina": ("calçamento", "chao", "rocha", "parede"),
    "campina": ("terra", "chao", "grama", "chao"),
    "lago": ("grama", "chao", "água", "agua"),
    "margem": ("água", "agua", "grama", "chao"),
    "antartic-field": ("neve", "chao", "monte de neve", "parede"),
    "cold-blue-grey": ("piso de aço", "chao", "bloco de aço", "parede"),
    "dark-frozen": ("chão da caverna", "chao", "gelo elevado", "parede"),
    "dark-green": ("piso do laboratório", "chao", "bancada", "parede"),
    "dark-violet": ("piso de pedra", "chao", "parede de pedra", "parede"),
    "deep-dark-blue": ("gelo da beira", "chao", "mar", "agua"),
    "dirty-antartic-industrial": ("neve suja", "chao", "concreto rachado", "parede"),
    "warm-dark-brown": ("piso do arquivo", "chao", "estante", "parede"),
}


class ErroTiles(Exception):
    pass


def normalizar(mascara: int) -> int:
    """Tira os cantos que não contam (sem as duas arestas vizinhas)."""
    for canto, a, b in ((NO, N, O), (NE, N, L), (SO, S, O), (SE, S, L)):
        if not (mascara & a and mascara & b):
            mascara &= ~canto
    return mascara


MASCARAS_VALIDAS = sorted({normalizar(m) for m in range(256)})  # as 47 do blob

# Quadrantes: (caixa dentro da peça, aresta 1, aresta 2, canto)
QUADRANTES = {
    "NO": ((0, 0, PECA // 2, PECA // 2), N, O, NO),
    "NE": ((PECA // 2, 0, PECA, PECA // 2), N, L, NE),
    "SO": ((0, PECA // 2, PECA // 2, PECA), S, O, SO),
    "SE": ((PECA // 2, PECA // 2, PECA, PECA), S, L, SE),
}


def _chave_quadrante(mascara: int, nome: str) -> tuple[bool, bool, bool]:
    _, a, b, c = QUADRANTES[nome]
    return bool(mascara & a), bool(mascara & b), bool(mascara & c)


def montar_por_quadrantes(mascara: int, pecas: dict[int, Image.Image]) -> Image.Image:
    """Monta a peça de uma máscara com quadrantes de outras que já existem."""
    nova = Image.new("RGBA", (PECA, PECA))
    for nome, (caixa, *_resto) in QUADRANTES.items():
        alvo = _chave_quadrante(mascara, nome)
        fonte = next((p for m, p in sorted(pecas.items()) if _chave_quadrante(m, nome) == alvo), None)
        if fonte is None:
            raise ErroTiles(f"nenhuma peça tem o quadrante {nome} da máscara {mascara}")
        nova.paste(fonte.crop(caixa), caixa[:2])
    return nova


def _orientacoes(peca: Image.Image) -> list[Image.Image]:
    giros = [peca, peca.rotate(90), peca.rotate(180), peca.rotate(270)]
    espelhos = [g.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for g in giros]
    return giros + espelhos


def variacoes(originais: list[Image.Image]) -> list[Image.Image]:
    """As originais primeiro, depois giros e espelhos, sem imagens repetidas."""
    vistas: set[bytes] = set()
    saida: list[Image.Image] = []
    candidatas = list(originais) + [o for peca in originais for o in _orientacoes(peca)[1:]]
    for peca in candidatas:
        dados = peca.tobytes()
        if dados not in vistas:
            vistas.add(dados)
            saida.append(peca)
        if len(saida) == MAX_VARIACOES:
            break
    return saida


def _arquivo(pasta: Path, tipo: str) -> Path | None:
    achados = sorted(pasta.glob(f"*-{tipo}-*.png"))
    return achados[0] if achados else None


def importar_tileset(pasta: Path) -> tuple[Image.Image, dict, Image.Image | None]:
    folha_godot = _arquivo(pasta, "godot")
    if folha_godot is None:
        raise ErroTiles(f"{pasta.name}: falta a folha -godot-")
    folha = Image.open(folha_godot).convert("RGBA")
    padrao = (12 * PECA, 4 * PECA)
    if folha.size == (24 * PECA, 8 * PECA):
        folha = folha.resize(padrao, Image.Resampling.NEAREST)
    if folha.size != padrao:
        raise ErroTiles(f"{pasta.name}: esperado 384x128 ou 768x256, recebido {folha.size}")
    pecas: dict[int, Image.Image] = {}
    cheios: list[Image.Image] = []
    vazios: list[Image.Image] = []
    for (c, r), mascara in GODOT_LAYOUT.items():
        peca = folha.crop((c * PECA, r * PECA, (c + 1) * PECA, (r + 1) * PECA))
        if mascara < 0:
            vazios.append(peca)
        elif mascara == 255:
            cheios.append(peca)
            pecas.setdefault(255, peca)
        else:
            pecas[mascara] = peca
    montadas = [m for m in MASCARAS_VALIDAS if m not in pecas]
    for mascara in montadas:
        pecas[mascara] = montar_por_quadrantes(mascara, pecas)
    lista_cheios = variacoes(cheios)
    lista_vazios = variacoes(vazios)
    ordem = [pecas[m] for m in MASCARAS_VALIDAS] + lista_cheios + lista_vazios
    linhas = (len(ordem) + COLUNAS - 1) // COLUNAS
    atlas = Image.new("RGBA", (COLUNAS * PECA, linhas * PECA))
    for i, peca in enumerate(ordem):
        atlas.paste(peca, ((i % COLUNAS) * PECA, (i // COLUNAS) * PECA))
    n = len(MASCARAS_VALIDAS)
    baixo, tipo_baixo, alto, tipo_alto = SEMANTICA.get(pasta.name, ("baixo", "chao", "alto", "parede"))
    manifesto = {
        "arquivo": f"{pasta.name}.png",
        "baixo": {"nome": baixo, "tipo": tipo_baixo},
        "alto": {"nome": alto, "tipo": tipo_alto},
        "blob": {str(m): i for i, m in enumerate(MASCARAS_VALIDAS)},
        "montadas": montadas,
        "cheio": list(range(n, n + len(lista_cheios))),
        "vazio": list(range(n + len(lista_cheios), n + len(lista_cheios) + len(lista_vazios))),
    }
    folha_wang = _arquivo(pasta, "wang")
    wang = None
    if folha_wang is not None:
        wang = Image.open(folha_wang).convert("RGBA")
        cantos: dict[str, list[list[int]]] = {}
        for (c, r), mascara in WANG_LAYOUT.items():
            cantos.setdefault(str(mascara), []).append([c, r])
        if len(cantos) != 16:
            raise ErroTiles(f"{pasta.name}: Wang incompleto")
        manifesto["wang"] = {"arquivo": f"{pasta.name}-wang.png", "peca": PECA_WANG, "cantos": cantos}
    return atlas, manifesto, wang


def importar(origem: Path, saida: Path) -> dict:
    pastas = sorted(p for p in origem.iterdir() if p.is_dir() and _arquivo(p, "godot"))
    if not pastas:
        raise ErroTiles(f"nenhum tileset com folha -godot- em {origem}")
    saida.mkdir(parents=True, exist_ok=True)
    tilesets = {}
    for pasta in pastas:
        atlas, manifesto, wang = importar_tileset(pasta)
        atlas.save(saida / manifesto["arquivo"], optimize=True)
        if wang is not None:
            wang.save(saida / manifesto["wang"]["arquivo"], optimize=True)
        tilesets[pasta.name] = manifesto
    tudo = {"versao": 1, "peca": PECA, "colunas": COLUNAS, "tilesets": tilesets}
    (saida / "tilesets.json").write_text(json.dumps(tudo, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    return tudo


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("origem", type=Path)
    parser.add_argument("--saida", type=Path, default=Path("apps/godot/assets/tiles"))
    args = parser.parse_args()
    try:
        tudo = importar(args.origem, args.saida)
    except ErroTiles as erro:
        print(f"erro: {erro}", file=sys.stderr)
        return 1
    for nome, t in tudo["tilesets"].items():
        print(f"{nome}: 47 máscaras ({len(t['montadas'])} montadas), {len(t['cheio'])} cheios, {len(t['vazio'])} vazios")
    return 0


if __name__ == "__main__":
    sys.exit(main())
