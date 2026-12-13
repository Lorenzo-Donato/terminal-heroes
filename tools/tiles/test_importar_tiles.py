"""Testes do importador de tilesets: python3 -m unittest discover -s tools/tiles"""
from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import importar_tiles as it  # noqa: E402


def _cor(mascara: int, quadrante: str) -> tuple[int, int, int, int]:
    """Cada quadrante pintado com a chave (aresta, aresta, canto) que ele representa."""
    a, b, c = it._chave_quadrante(mascara, quadrante)
    return (40 + 200 * a, 40 + 200 * b, 40 + 200 * c, 255)


def _peca(mascara: int, ruido: int = 0) -> Image.Image:
    peca = Image.new("RGBA", (it.PECA, it.PECA))
    for nome, (caixa, *_r) in it.QUADRANTES.items():
        peca.paste(Image.new("RGBA", (caixa[2] - caixa[0], caixa[3] - caixa[1]), _cor(mascara, nome)), caixa[:2])
    if ruido:  # um pixel diferente, para as variações não serem iguais
        peca.putpixel((ruido % 30 + 1, 1), (ruido, 0, 0, 255))
    return peca


def _folha_godot() -> Image.Image:
    folha = Image.new("RGBA", (12 * it.PECA, 4 * it.PECA))
    vistos = 0
    for (c, r), m in it.GODOT_LAYOUT.items():
        vistos += 1
        peca = _peca(max(m, 0), ruido=vistos if m in (255, -1) else 0)
        folha.paste(peca, (c * it.PECA, r * it.PECA))
    return folha


class TestesMascaras(unittest.TestCase):
    def test_47_mascaras_do_blob(self):
        self.assertEqual(len(it.MASCARAS_VALIDAS), 47)
        self.assertIn(0, it.MASCARAS_VALIDAS)
        self.assertIn(255, it.MASCARAS_VALIDAS)

    def test_normalizar_tira_canto_sem_arestas(self):
        self.assertEqual(it.normalizar(it.NO), 0)
        self.assertEqual(it.normalizar(it.N | it.O | it.NO), it.N | it.O | it.NO)
        self.assertEqual(it.normalizar(it.N | it.NO), it.N)

    def test_layout_da_godot_cobre_45_mascaras(self):
        mascaras = {m for m in it.GODOT_LAYOUT.values() if m >= 0}
        self.assertTrue(mascaras <= set(it.MASCARAS_VALIDAS))
        self.assertEqual(set(it.MASCARAS_VALIDAS) - mascaras, {126, 219})
        self.assertEqual(list(it.GODOT_LAYOUT.values()).count(-1), 1)

    def test_wang_tem_os_16_cantos(self):
        self.assertEqual(set(it.WANG_LAYOUT.values()), set(range(16)))


class TestesPecas(unittest.TestCase):
    def test_montar_por_quadrantes_usa_a_chave_certa(self):
        pecas = {m: _peca(m) for m in it.MASCARAS_VALIDAS if m not in (126, 219)}
        for m in (126, 219):
            nova = it.montar_por_quadrantes(m, pecas)
            self.assertEqual(nova.tobytes(), _peca(m).tobytes(), f"máscara {m}")

    def test_montar_sem_fonte_falha(self):
        with self.assertRaises(it.ErroTiles):
            it.montar_por_quadrantes(255, {0: _peca(0)})

    def test_variacoes_sem_repetir_e_originais_primeiro(self):
        lisa = Image.new("RGBA", (it.PECA, it.PECA), (9, 9, 9, 255))
        self.assertEqual(len(it.variacoes([lisa])), 1)  # girar uma peça lisa não muda nada
        torta = _peca(0, ruido=3)
        saida = it.variacoes([torta])
        self.assertEqual(saida[0].tobytes(), torta.tobytes())
        self.assertEqual(len({p.tobytes() for p in saida}), len(saida))
        self.assertLessEqual(len(saida), it.MAX_VARIACOES)
        self.assertGreater(len(saida), 1)


class TestesImportar(unittest.TestCase):
    def test_importa_tileset_e_manifesto(self):
        with tempfile.TemporaryDirectory() as tmp:
            origem = Path(tmp, "origem")
            pasta = origem / "deep-dark-blue"
            pasta.mkdir(parents=True)
            _folha_godot().save(pasta / "pixellab-tileset-mar-godot-1.png")
            Image.new("RGBA", (80, 64)).save(pasta / "pixellab-tileset-mar-wang-1.png")
            Path(origem, "vazia").mkdir()
            saida = Path(tmp, "saida")
            tudo = it.importar(origem, saida)
            self.assertEqual(list(tudo["tilesets"]), ["deep-dark-blue"])
            t = tudo["tilesets"]["deep-dark-blue"]
            self.assertEqual(t["alto"], {"nome": "mar", "tipo": "agua"})
            self.assertEqual(t["baixo"]["tipo"], "chao")
            self.assertEqual(len(t["blob"]), 47)
            self.assertEqual(t["montadas"], [126, 219])
            self.assertEqual(len(t["cheio"]), it.MAX_VARIACOES)  # 3 originais + giros
            self.assertEqual(len(t["wang"]["cantos"]), 16)
            atlas = Image.open(saida / "deep-dark-blue.png")
            total = 47 + len(t["cheio"]) + len(t["vazio"])
            self.assertEqual(atlas.size, (it.COLUNAS * it.PECA, -(-total // it.COLUNAS) * it.PECA))
            i = t["blob"]["126"]
            peca = atlas.crop(((i % 8) * 32, (i // 8) * 32, (i % 8 + 1) * 32, (i // 8 + 1) * 32))
            self.assertEqual(peca.tobytes(), _peca(126).tobytes())
            disco = json.loads((saida / "tilesets.json").read_text(encoding="utf-8"))
            self.assertEqual(disco, json.loads(json.dumps(tudo)))

    def test_exportacao_em_dobro_preserva_mascaras_e_variacoes(self):
        with tempfile.TemporaryDirectory() as tmp:
            pasta = Path(tmp)
            arquivo = pasta / "madeira-godot-1.png"
            folha = _folha_godot()
            folha.save(arquivo)
            original, dados, _ = it.importar_tileset(pasta)
            folha.resize((768, 256), Image.Resampling.NEAREST).save(arquivo)
            reduzido, manifesto, _ = it.importar_tileset(pasta)
            self.assertEqual(dados, manifesto)
            self.assertEqual(original.tobytes(), reduzido.tobytes())

    def test_folha_com_tamanho_errado(self):
        with tempfile.TemporaryDirectory() as tmp:
            pasta = Path(tmp, "x")
            pasta.mkdir()
            Image.new("RGBA", (100, 100)).save(pasta / "a-godot-1.png")
            with self.assertRaises(it.ErroTiles):
                it.importar_tileset(pasta)

    def test_sem_tilesets(self):
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(it.ErroTiles):
                it.importar(Path(tmp), Path(tmp, "saida"))


if __name__ == "__main__":
    unittest.main()
