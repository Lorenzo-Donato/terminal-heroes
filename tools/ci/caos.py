"""Executa mundos independentes em pares e preserva o rastro de cada falha."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import sys


def executar(seed):
    comando = [str(Path(sys.argv[1]).resolve()), "--headless", "--path", "apps/godot",
               "--fixed-fps", "60", "--script", "res://testes/caos.gd", "--", str(seed)]
    resultado = subprocess.run(comando, capture_output=True, timeout=90)
    log = (resultado.stdout + resultado.stderr).decode("utf-8", errors="replace")
    print(log, flush=True)
    return (resultado.returncode == 0 and "falhas=0" in log
            and "ERROR:" not in log)


if __name__ == "__main__":
    sementes = list(map(int, sys.argv[2:])) or [17, 53, 119, 317, 24101, 24102]
    with ThreadPoolExecutor(max_workers=2) as pool:
        resultados = list(pool.map(executar, sementes))
    sys.exit(int(not all(resultados)))
