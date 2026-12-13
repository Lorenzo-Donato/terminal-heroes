"""Testes do importador de sprites: python3 -m unittest discover -s tools/sprites"""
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
import importar  # noqa: E402


def _png(tamanho: int, pes_y: int, largura: int = 10) -> bytes:
    """Quadro com um bloco opaco centrado cujo ponto mais baixo é pes_y - 1."""
    imagem = Image.new("RGBA", (tamanho, tamanho), (0, 0, 0, 0))
    esquerda = tamanho // 2 - largura // 2
    for x in range(esquerda, esquerda + largura):
        for y in range(pes_y - 20, pes_y):
            imagem.putpixel((x, y), (255, 0, 0, 255))
    saida = io.BytesIO()
    imagem.save(saida, format="PNG")
    return saida.getvalue()


def _zip_falso(caminho: Path, canvas_caminhada: int = 56, quadros: int = 8) -> None:
    rotacoes, caminhada = {}, {}
    with zipfile.ZipFile(caminho, "w") as zipe:
        for direcao in importar.DIRECOES:
            rotacoes[direcao] = f"Idle/rotations/{direcao}.png"
            zipe.writestr(rotacoes[direcao], _png(48, 41))
            caminhada[direcao] = []
            for i in range(quadros):
                nome = f"Idle/animations/Walking/{direcao}/frame_{i:03}.png"
                caminhada[direcao].append(nome)
                zipe.writestr(nome, _png(canvas_caminhada, 46 - (i % 2)))  # passo: o pé sobe 1 px
        metadados = {"states": [{"frames": {"rotations": rotacoes, "animations": {"Idle": {}, "walking": caminhada, "Running": {}}}}]}
        zipe.writestr("metadata.json", json.dumps(metadados))


class TesteImportar(unittest.TestCase):
    def test_folha_alinhada_pelos_pes(self) -> None:
        with tempfile.TemporaryDirectory() as pasta:
            origem = Path(pasta) / "export"
            (origem / "peng-teste").mkdir(parents=True)
            _zip_falso(origem / "peng-teste" / "personagem.zip")
            saida = Path(pasta) / "saida"
            self.assertEqual(importar.importar(origem, saida), ["peng-teste"])
            folha = Image.open(saida / "peng-teste.png")
            self.assertEqual(folha.size, (64 * 9, 64 * 8))
            alfa = folha.getchannel("A")
            parado = alfa.crop((0, 0, 64, 64)).getbbox()
            passo = alfa.crop((64, 0, 128, 64)).getbbox()
            passo_alto = alfa.crop((128, 0, 192, 64)).getbbox()
            self.assertEqual(parado[3], importar.BASE_Y, "parado com os pés na linha de base")
            self.assertEqual(passo[3], importar.BASE_Y, "canvas maior da caminhada alinhado pelos pés")
            self.assertEqual(passo_alto[3], importar.BASE_Y - 1, "o balanço do passo é mantido")
            self.assertEqual((parado[0] + parado[2]) // 2, importar.CENTRO_X, "centrado na célula")

    def test_quadros_faltando(self) -> None:
        with tempfile.TemporaryDirectory() as pasta:
            origem = Path(pasta) / "export"
            (origem / "peng-teste").mkdir(parents=True)
            _zip_falso(origem / "peng-teste" / "personagem.zip", quadros=6)
            with self.assertRaises(importar.ErroImportacao):
                importar.importar(origem, Path(pasta) / "saida")

    def test_sem_personagens(self) -> None:
        with tempfile.TemporaryDirectory() as pasta:
            with self.assertRaises(importar.ErroImportacao):
                importar.importar(Path(pasta), Path(pasta) / "saida")


if __name__ == "__main__":
    unittest.main()
