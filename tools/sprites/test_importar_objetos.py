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
    largura = min(20, tamanho - 4)
    imagem = Image.new("RGBA", (tamanho, tamanho))
    for x in range(2, 2 + largura):
        for y in range(base - 15, base):
            imagem.putpixel((x, y), (0, 200, 0, 255))
    saida = io.BytesIO()
    imagem.save(saida, format="PNG")
    return saida.getvalue()


def _zip(caminho: Path, quadros: int = 0, tamanho: int = 48, base: int = 44, lado: bool = False) -> None:
    caminho.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(caminho, "w") as zipe:
        zipe.writestr("obj/rotations/north.png", _png(base - 10, tamanho))
        zipe.writestr("obj/rotations/south.png", _png(base, tamanho))
        if lado:
            zipe.writestr("obj/rotations/east.png", _png(base - 2, tamanho))
        for i in range(quadros):
            zipe.writestr(f"obj/animations/abrir/south/frame_{i:03}.png", _png(base - 4, tamanho))
            zipe.writestr(f"obj/animations/abrir/north/frame_{i:03}.png", _png(base - 20, tamanho))


class TestesObjetos(unittest.TestCase):
    def test_importa_categorias_vista_de_frente_e_animacao(self):
        with tempfile.TemporaryDirectory() as tmp:
            origem = Path(tmp, "objects")
            _zip(origem / "a" / "Heavy_dark_gray_industrial_saf (2).zip", base=40)
            _zip(origem / "a" / "Heavy_dark_gray_industrial_saf.zip")
            _zip(origem / "b" / "Closed_reinforced_industrial_s.zip", quadros=4, tamanho=34, base=31, lado=True)
            saida = Path(tmp, "saida")
            tudo = io_.importar(origem, saida)
            ids = [o["id"] for o in tudo["objetos"]]
            self.assertEqual(ids, ["cofre-00", "cofre-01", "portao-00"])
            self.assertNotIn("lado", tudo["objetos"][0])  # só portões têm a vista de lado
            cofre = tudo["objetos"][0]
            self.assertEqual((cofre["categoria"], cofre["lugar"]), ("cofre", "chao"))
            lado = io_.TAMANHOS["cofre"]
            self.assertEqual((cofre["quadro"], cofre["ajuste"]), (lado, "fracao"))  # 48 -> 32
            self.assertAlmostEqual(cofre["base"], 44 * lado / 48, delta=1.5)  # da vista south
            self.assertEqual(Image.open(saida / "cofre-00.png").size, (lado, lado))
            portao = tudo["objetos"][2]
            self.assertEqual(portao["lugar"], "porta")
            self.assertEqual(portao["abrir"]["quadros"], 4)
            porta = io_.TAMANHOS["portao"]
            self.assertEqual((portao["quadro"], portao["ajuste"]), (porta, "original"))
            self.assertEqual(Image.open(saida / "portao-00-abrir.png").size, (porta * 4, porta))
            self.assertEqual(portao["lado"]["arquivo"], "portao-00-lado.png")
            self.assertEqual(Image.open(saida / "portao-00-lado.png").size, (porta, porta))
            self.assertEqual(json.loads((saida / "objetos.json").read_text(encoding="utf-8"))["versao"], 3)

    def test_asset_no_tamanho_final_entra_como_veio(self):
        with tempfile.TemporaryDirectory() as tmp:
            origem = Path(tmp, "objects")
            _zip(origem / "a" / "Small_red_rotating_emergency_a.zip", tamanho=24, base=22)  # alarme 24
            _zip(origem / "b" / "Retro_industrial_CCTV_security.zip", tamanho=48)          # câmera 48 = 2x
            tudo = io_.importar(origem, Path(tmp, "saida"))
            alarme, camera = tudo["objetos"]
            self.assertEqual((alarme["quadro"], alarme["ajuste"]), (24, "original"))
            self.assertEqual((camera["quadro"], camera["ajuste"]), (24, "metade"))
            original = Image.open(io.BytesIO(_png(22, 24)))
            importado = Image.open(Path(tmp, "saida", "alarme-00.png")).convert("RGBA")
            self.assertEqual(importado.tobytes(), original.tobytes())

    def test_lote_do_pixellab_sem_repetidos(self):
        with tempfile.TemporaryDirectory() as tmp:
            pasta = Path(tmp, "objects", "alarms")
            pasta.mkdir(parents=True)
            for nome, bases in (("lote.zip", (20, 21, 22)), ("lote (1).zip", (22, 23))):
                with zipfile.ZipFile(pasta / nome, "w") as zipe:
                    zipe.writestr("metadata.json", "{}")
                    for i, base in enumerate(bases, start=1):
                        sufixo = "" if i == 1 else f"_{i}"
                        objeto = f"Small_red_rotating_emergency_a{sufixo}"
                        zipe.writestr(f"objects/{objeto}/rotations/{objeto}.png", _png(base, 24))
            saida = Path(tmp, "saida")
            saida.mkdir()
            (saida / "alarme-99.png").write_bytes(b"velho")
            tudo = io_.importar(Path(tmp, "objects"), saida)
            self.assertEqual([o["id"] for o in tudo["objetos"]], ["alarme-00", "alarme-01", "alarme-02", "alarme-03"])
            self.assertTrue(all(o["ajuste"] == "original" for o in tudo["objetos"]))
            self.assertFalse((saida / "alarme-99.png").exists())  # sobras de importações antigas saem

    def test_tamanhos_em_proporcao(self):
        t = io_.TAMANHOS
        self.assertEqual(set(t), {c for c, _ in io_.CATEGORIAS.values()})
        self.assertLessEqual(t["alarme"], t["crt"])
        self.assertLessEqual(t["cofre"], t["crt"])
        self.assertEqual(t["portao"], 34)  # a largura da porta e 1 px de batente de cada lado
        self.assertTrue(all(t[c] < 64 for c in t))  # menores que o quadro do pinguim

    def test_metade_e_exata_e_nao_mistura_cores(self):
        imagem = Image.new("RGBA", (4, 4), (0, 0, 0, 0))
        for x in range(4):
            imagem.putpixel((x, 0), (10, 10, 10, 255))   # contorno escuro de 1 px
            imagem.putpixel((x, 1), (200, 50, 50, 255))  # corpo vermelho
        imagem.putpixel((0, 3), (200, 50, 50, 255))      # pixel solto: some
        menor, ajuste = io_.ajustar(imagem, 2)
        self.assertEqual((menor.size, ajuste), ((2, 2), "metade"))
        self.assertEqual(menor.getpixel((0, 0)), (10, 10, 10, 255))  # empate: o contorno ganha
        self.assertEqual(menor.getpixel((0, 1))[3], 0)
        cores_novas = {c for c in menor.getdata() if c[3]} - {(10, 10, 10, 255), (200, 50, 50, 255)}
        self.assertEqual(cores_novas, set())

    def test_fracao_mantem_alfa_binario(self):
        imagem = Image.open(io.BytesIO(_png(44)))
        menor, ajuste = io_.ajustar(imagem, 30)
        self.assertEqual((menor.size, ajuste), ((30, 30), "fracao"))
        self.assertTrue(set(menor.getchannel("A").getdata()) <= {0, 255})
        self.assertIs(io_.ajustar(imagem, 48)[0], imagem)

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
            _zip(Path(tmp, "o", "x", "Heavy_dark_gray_industrial_saf.zip"), tamanho=200, base=100)
            with self.assertRaises(io_.ErroObjetos):
                io_.importar(Path(tmp, "o"), Path(tmp, "s"))


if __name__ == "__main__":
    unittest.main()
