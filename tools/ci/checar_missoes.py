"""Confere o schema dos manifestos antes de compilar o labd."""
import json
from pathlib import Path
import sys

from jsonschema import Draft202012Validator


PASTA = Path(__file__).resolve().parent
MISSOES = PASTA.parents[1] / "content" / "missions"
TRADUCOES = PASTA.parents[1] / "apps" / "godot" / "i18n" / "en.json"


def checar(arquivo, validador):
    try:
        dados = json.loads(arquivo.read_text(encoding="utf-8"))
    except (OSError, ValueError) as erro:
        return [f"{arquivo}: {erro}"]

    erros = [
        f"{arquivo} {erro.json_path}: {erro.message}"
        for erro in sorted(validador.iter_errors(dados), key=lambda erro: erro.json_path)
    ]
    if erros:
        return erros
    if dados["nome"] != arquivo.stem:
        erros.append(f"{arquivo}: nome deve ser {arquivo.stem!r}")
    identidades = [terminal["id"] for terminal in dados.get("terminais", [])]
    if len(identidades) != len(set(identidades)):
        erros.append(f"{arquivo}: os terminais devem ter identidades distintas")
    sondas = [sonda["id"] for sonda in dados.get("sondas", [])]
    if len(sondas) != len(set(sondas)):
        erros.append(f"{arquivo}: as sondas devem ter identidades distintas")
    return erros


def checar_pedagogia(arquivos, catalogo):
    caminho = TRADUCOES.with_name(f"{catalogo}.json")
    try:
        dados = json.loads(caminho.read_text(encoding="utf-8"))
        estudos = dados.get("pedagogia") if isinstance(dados, dict) else None
    except (OSError, ValueError) as erro:
        return [f"{caminho}: {erro}"]
    if not isinstance(estudos, dict):
        return [f"{caminho}: falta o grupo pedagogia"]
    erros = []
    for arquivo in arquivos:
        try:
            missao = json.loads(arquivo.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue  # checar já informa o erro do manifesto
        if not isinstance(missao, dict) or not isinstance(missao.get("objetivos", []), list):
            continue
        estudo = estudos.get(arquivo.stem)
        campos = ["entrada", "conceitos"]
        objetivos = missao.get("objetivos", [])
        if objetivos and all(isinstance(o, dict) for o in objetivos):
            campos.extend(f"feedback_{i}" for i in range(len(objetivos)))
        if not isinstance(estudo, dict):
            erros.append(f"{caminho}: falta o estudo de {arquivo.stem}")
            continue
        for campo in campos:
            texto = estudo.get(campo)
            if not isinstance(texto, str) or not texto.strip():
                erros.append(f"{caminho}: falta {arquivo.stem}.{campo}")
    return erros


def checar_handbook(arquivos):
    caminho = TRADUCOES.with_name("curriculo.json")
    try:
        curriculo = json.loads(caminho.read_text(encoding="utf-8"))
        catalogos = {
            idioma: json.loads(TRADUCOES.with_name(f"{idioma}.json").read_text(encoding="utf-8"))
            for idioma in ("pt", "en")
        }
        missoes = {
            arquivo.stem: json.loads(arquivo.read_text(encoding="utf-8"))
            for arquivo in arquivos if arquivo.stem not in ("treino", "two-penguin-review")
        }
    except (OSError, ValueError) as erro:
        return [f"{caminho}: {erro}"]
    if not isinstance(curriculo, dict) or curriculo.keys() != missoes.keys():
        return [f"{caminho}: falta ou sobra uma missão no Handbook"]
    erros = []
    conceitos = set()
    for missao, objetivos in curriculo.items():
        if not isinstance(objetivos, list) or len(objetivos) != len(missoes[missao]["objetivos"]):
            erros.append(f"{caminho}: número de objetivos divergente para {missao}")
            continue
        for i, ids in enumerate(objetivos, start=1):
            if not isinstance(ids, list) or not ids or any(not isinstance(id, str) or not id for id in ids):
                erros.append(f"{caminho}: {missao}, objetivo {i}, precisa de IDs de conceitos")
                continue
            conceitos.update(ids)
    for idioma, catalogo in catalogos.items():
        fichas = catalogo.get("handbook") if isinstance(catalogo, dict) else None
        if not isinstance(fichas, dict):
            erros.append(f"{idioma}.json: falta o grupo handbook")
            continue
        for id in sorted(conceitos):
            ficha = fichas.get(id)
            if not isinstance(ficha, list) or len(ficha) != 4 or any(not isinstance(t, str) or not t.strip() for t in ficha):
                erros.append(f"{idioma}.json: ficha incompleta para {id}")
    return erros


def main():
    schema = json.loads((PASTA / "missao.schema.json").read_text(encoding="utf-8"))
    Draft202012Validator.check_schema(schema)
    validador = Draft202012Validator(schema)
    arquivos = [Path(arg) for arg in sys.argv[1:]] or sorted(MISSOES.glob("*.json"))
    if not arquivos:
        print(f"{MISSOES}: nenhum manifesto encontrado", file=sys.stderr)
        return 1

    erros = [erro for arquivo in arquivos for erro in checar(arquivo, validador)]
    if not erros and not sys.argv[1:]:
        erros.extend(checar_handbook(arquivos))
    for idioma in ("pt", "en"):
        erros.extend(checar_pedagogia(arquivos, idioma))
    try:
        traducoes = json.loads(TRADUCOES.read_text(encoding="utf-8")).get("missoes")
    except (OSError, ValueError) as erro:
        erros.append(f"{TRADUCOES}: {erro}")
        traducoes = {}
    if not isinstance(traducoes, dict):
        erros.append(f"{TRADUCOES}: esperado um objeto por missão")
        traducoes = {}
    for arquivo in arquivos:
        try:
            dados = json.loads(arquivo.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        if not isinstance(dados, dict):
            continue
        traducao = traducoes.get(arquivo.stem)
        if not isinstance(traducao, dict):
            erros.append(f"{TRADUCOES}: falta {arquivo.stem}")
            continue
        for chave, quantidade in (("objectives", len(dados.get("objetivos", []))),
                                  ("hints", len(dados.get("dicas", [])))):
            textos = traducao.get(chave)
            if not isinstance(textos, list) or len(textos) != quantidade or any(
                not isinstance(t, str) or not t.strip() or len(t) > 4096 for t in textos
            ):
                erros.append(f"{TRADUCOES}: {arquivo.stem}.{chave} precisa de {quantidade} textos")
        if not isinstance(traducao.get("title"), str) or not traducao["title"].strip():
            erros.append(f"{TRADUCOES}: falta o título de {arquivo.stem}")
        for passo in dados.get("preparacao", []):
            destino = passo.get("comando", [""])[-1]
            if destino.endswith(("README-en.txt", "welcome-en.txt")):
                entrada = passo.get("entrada", "")
                longas = [i for i, linha in enumerate(entrada.splitlines(), start=1) if len(linha) > 44]
                if longas:
                    erros.append(f"{arquivo}: {destino} tem linha(s) acima de 44 colunas: {longas}")
    if not sys.argv[1:]:
        for nome in traducoes.keys() - {arquivo.stem for arquivo in arquivos}:
            erros.append(f"{TRADUCOES}: tradução sem missão: {nome}")
    if erros:
        print("\n".join(erros), file=sys.stderr)
        return 1
    print(f"{len(arquivos)} manifestos válidos")
    return 0


if __name__ == "__main__":
    sys.exit(main())
