"""Confere o schema dos manifestos antes de compilar o labd."""
import json
from pathlib import Path
import sys

from jsonschema import Draft202012Validator


PASTA = Path(__file__).resolve().parent
MISSOES = PASTA.parents[1] / "content" / "missions"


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


def main():
    schema = json.loads((PASTA / "missao.schema.json").read_text(encoding="utf-8"))
    Draft202012Validator.check_schema(schema)
    validador = Draft202012Validator(schema)
    arquivos = [Path(arg) for arg in sys.argv[1:]] or sorted(MISSOES.glob("*.json"))
    if not arquivos:
        print(f"{MISSOES}: nenhum manifesto encontrado", file=sys.stderr)
        return 1

    erros = [erro for arquivo in arquivos for erro in checar(arquivo, validador)]
    if erros:
        print("\n".join(erros), file=sys.stderr)
        return 1
    print(f"{len(arquivos)} manifestos válidos")
    return 0


if __name__ == "__main__":
    sys.exit(main())
