"""Testes do importador de objetos: python3 -m unittest discover -s tools/sprites"""
from __future__ import annotations

import io
import json
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import importar_objetos as io_  # noqa: E402


def _png(base: int, tamanho: int = 48) -> bytes:
    imagem = Image.new("RGBA", (tamanho, tamanho))
    for x in range(10, 30):
        for y in range(base - 15, base):
            imagem.putpixel((x, y), (0, 200, 0, 255))
    saida = io.BytesIO()
    imagem.save(saida, format="PNG")
    return saida.getvalue()


def _zip(caminho: Path, quadros: int = 0, tamanho: int = 48) -> None:
    caminho.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(caminho, "w") as zipe:
        zipe.writestr("obj/rotations/north.png", _png(30, tamanho))
        zipe.writestr("obj/rotations/south.png", _png(44, tamanho))
        for i in range(quadros):
            zipe.writestr(f"obj/animations/abrir/south/frame_{i:03}.png", _png(40, tamanho))
            zipe.writestr(f"obj/animations/abrir/north/frame_{i:03}.png", _png(20, tamanho))


class TestesObjetos(unittest.TestCase):
    def test_importa_categorias_vista_de_frente_e_animacao(self):
        with tempfile.TemporaryDirectory() as tmp:
            origem = Path(tmp, "objects")
            _zip(origem / "a" / "Heavy_dark_gray_industrial_saf (2).zip")
            _zip(origem / "a" / "Heavy_dark_gray_industrial_saf.zip")
            _zip(origem / "b" / "Closed_reinforced_industrial_s.zip", quadros=4)
            saida = Path(tmp, "saida")
            tudo = io_.importar(origem, saida)
            ids = [o["id"] for o in tudo["objetos"]]
            self.assertEqual(ids, ["cofre-00", "cofre-01", "portao-00"])
            cofre = tudo["objetos"][0]
            self.assertEqual((cofre["categoria"], cofre["lugar"]), ("cofre", "chao"))
            lado = round(48 * io_.ESCALAS["cofre"])
            self.assertEqual(cofre["quadro"], lado)
            self.assertAlmostEqual(cofre["base"], 44 * io_.ESCALAS["cofre"], delta=1.5)  # da vista south
            self.assertAlmostEqual(cofre["largura"], 20 * io_.ESCALAS["cofre"], delta=1.5)
            self.assertEqual(Image.open(saida / "cofre-00.png").size, (lado, lado))
            portao = tudo["objetos"][2]
            self.assertEqual(portao["lugar"], "porta")
            self.assertEqual(portao["abrir"]["quadros"], 4)
            lado_portao = portao["quadro"]
            self.assertEqual(Image.open(saida / "portao-00-abrir.png").size, (lado_portao * 4, lado_portao))
            self.assertEqual(json.loads((saida / "objetos.json").read_text(encoding="utf-8"))["versao"], 2)

    def test_escalas_em_proporcao(self):
        e = io_.ESCALAS
        self.assertEqual(set(e), {c for c, _ in io_.CATEGORIAS.values()})
        self.assertLess(e["alarme"], e["camera"])
        self.assertLess(e["camera"], e["crt"])
        self.assertLess(e["crt"], e["cofre"])
        self.assertTrue(all(0 < v <= 1 for v in e.values()))
        self.assertEqual(round(48 * e["portao"]), 36)  # bbox de ~43 px vira a largura da porta (32 px)

    def test_reduzir_mantem_alfa_binario(self):
        imagem = Image.open(io.BytesIO(_png(44)))
        menor = io_.reduzir(imagem, 0.5)
        self.assertEqual(menor.size, (24, 24))
        self.assertTrue(set(menor.getchannel("A").getdata()) <= {0, 255})
        self.assertIs(io_.reduzir(imagem, 1.0), imagem)

    def test_toda_categoria_tem_lugar_conhecido(self):
        for categoria, lugar in io_.CATEGORIAS.values():
            self.assertIn(lugar, ("chao", "parede", "porta"), categoria)

    def test_objeto_sem_categoria(self):
        with tempfile.TemporaryDirectory() as tmp:
            _zip(Path(tmp, "o", "x", "Desconhecido.zip"))
            with self.assertRaises(io_.ErroObjetos):
                io_.importar(Path(tmp, "o"), Path(tmp, "s"))

    def test_quadro_de_tamanho_errado(self):
        with tempfile.TemporaryDirectory() as tmp:
            _zip(Path(tmp, "o", "x", "Heavy_dark_gray_industrial_saf.zip"), tamanho=64)
            with self.assertRaises(io_.ErroObjetos):
                io_.importar(Path(tmp, "o"), Path(tmp, "s"))


if __name__ == "__main__":
    unittest.main()
