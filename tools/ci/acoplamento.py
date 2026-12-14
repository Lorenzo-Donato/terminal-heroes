"""Acoplamento estático entre class_name globais do Godot. Execute na raiz."""
import re
from pathlib import Path
import io
import tokenize

def referencias(p):
    # Literais, comentários e atributos não contam como referências a classes globais.
    tokens = tokenize.generate_tokens(io.StringIO(p.read_text(encoding="utf8").expandtabs()).readline)
    nomes = set()
    anterior = ""
    for token in tokens:
        if token.type == tokenize.NAME and anterior != ".":
            nomes.add(token.string)
        anterior = token.string
    return nomes


def grafo():
    arquivos = {}
    for p in Path("apps/godot/scripts").rglob("*.gd"):
        classe = re.search(r"^class_name (\w+)", p.read_text(encoding="utf8"), re.M)
        if classe:
            arquivos[classe[1]] = p
    return {nome: (referencias(p) & arquivos.keys()) - {nome}
            for nome, p in arquivos.items()}


def medir(g):
    for nome, deps in g.items():
        ca = sum(nome in outros for outros in g.values())
        yield len(deps), ca, nome


# Pares diretos legados. Reduzir a lista ao remover o último caminho de volta.
PARES = {
    ("AtalhosTerminal", "Configuracoes"),
    ("Campanha", "ContextoPedagogico"),
    ("Campanha", "Progresso"),
    ("ClienteLabd", "Configuracoes"),
    ("Configuracoes", "Saves"),
    ("Configuracoes", "TerminalVivo"),
    ("DescarteCampanhas", "Saves"),
    ("Estacao", "Teatro"),
    ("RotaSinais", "Teatro"),
}
LIMITES_CE = {"Estacao": 26, "Teatro": 16, "RotaSinais": 11}


def violacoes(g):
    for nome, deps in g.items():
        limite = LIMITES_CE.get(nome, 10)
        if len(deps) > limite:
            yield f"{nome} depende de {len(deps)} classes (máximo {limite})"
        for alvo in sorted(deps):
            if nome < alvo and nome in g[alvo] and (nome, alvo) not in PARES:
                yield f"Novo ciclo direto {nome} ↔ {alvo}"


if __name__ == "__main__":
    dependencias = grafo()
    if not LIMITES_CE.keys() <= dependencias.keys():
        raise SystemExit("Grafo incompleto. Execute na raiz e confira as classes monitoradas.")
    print("Ce  Ca  Classe")
    for ce, ca, classe in sorted(medir(dependencias), reverse=True):
        print(f"{ce:2}  {ca:2}  {classe}")
    problemas = list(violacoes(dependencias))
    for problema in problemas:
        print(problema)
    raise SystemExit(int(bool(problemas)))
