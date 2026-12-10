#!/usr/bin/env python3
"""Fitness functions de arquitetura e painel HTML do Terminal Heroes (ADR 0007).

Uso:
    python3 tools/painel/gerar.py            # regenera docs/painel/arquitetura.html e o histórico
    python3 tools/painel/gerar.py --checar   # só as fitness functions (sai 1 se alguma falhar)

Depende de `lizard` (pip install lizard==1.26.1) para complexidade ciclomática.
Todo o resto é biblioteca padrão. O HTML gerado é autocontido (CSS e SVG embutidos, sem rede).
"""
from __future__ import annotations

import argparse
import datetime as dt
import html
import json
import re
import sys
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
SRC = RAIZ / "libs" / "labd" / "src"
TESTES = RAIZ / "libs" / "labd" / "tests"
GODOT = RAIZ / "apps" / "godot"
CMAKE_LABD = RAIZ / "libs" / "labd" / "CMakeLists.txt"
PAINEL = RAIZ / "docs" / "painel"
HISTORICO = PAINEL / "historico.json"

LIMITE_CCN = 15        # complexidade ciclomática por função (McCabe/NIST: 10 a 15)
LIMITE_LINHAS = 80     # linhas por função
LIMITE_PARAMETROS = 6  # acima disso, agrupe num struct
LIMITE_ARQUIVO = 800   # linhas por arquivo-fonte
LIMITE_COLUNAS = 44    # textos de missão em .txt: cabem no terminal acoplado sem quebrar palavras
MISSOES = RAIZ / "content" / "missions"

# ADR 0007: portas no núcleo, adaptadores e domínio só dependem dele, só o app junta tudo.
CAMADAS = {
    "nucleo": set(),
    "processo": {"nucleo"},
    "laboratorio": {"nucleo"},
    "sessao": {"nucleo"},
    "vt": {"nucleo"},
    "protocolo": {"nucleo", "sessao"},
    "missao": {"nucleo", "laboratorio"},
    "app": {"nucleo", "processo", "laboratorio", "sessao", "vt", "protocolo", "missao"},
}
ORDEM = ["nucleo", "processo", "laboratorio", "sessao", "vt", "protocolo", "missao", "app"]
DESCRICAO = {
    "nucleo": "vocabulário, portas e validação de identificadores",
    "processo": "adaptador POSIX: fork/exec, prazo, limite de saída",
    "laboratorio": "backends de laboratório (Podman)",
    "sessao": "sessão de terminal: processo + tela, revisões",
    "vt": "adaptador do emulador de terminal (libghostty-vt)",
    "protocolo": "protocolo local JSON Lines: pedidos, teclas, grade, servidor",
    "missao": "manifesto, preparação e validação por acesso efetivo",
    "app": "executável labd e linha de comando",
}
INCLUDE_LOCAL = re.compile(r'^\s*#\s*include\s+"([^"]+)"', re.M)
INCLUDE_SISTEMA = re.compile(r'^\s*#\s*include\s+<([^>]+)>', re.M)
CHAMADA_SHELL = re.compile(r"\b(?:std::)?(?:system|popen)\s*\(")
CHAMADA_PROCESSO = re.compile(r"\b(?:fork|execvp|execv|execl|execlp|posix_spawn)\s*\(")
ABSTRATA = re.compile(r"virtual[^;{]*=\s*0\s*;")
CLASSE = re.compile(r"^\s*(?:class|struct)\s+\w+[^;]*\{", re.M)


@dataclass
class Funcao:
    nome: str
    arquivo: str
    linha: int
    ccn: int
    linhas: int
    parametros: int


@dataclass
class Modulo:
    nome: str
    arquivos: list[Path] = field(default_factory=list)
    nloc: int = 0
    funcoes: list[Funcao] = field(default_factory=list)
    depende: set[str] = field(default_factory=set)
    classes: int = 0
    abstratas: int = 0


@dataclass
class Checagem:
    nome: str
    regra: str
    violacoes: list[str]

    @property
    def ok(self) -> bool:
        return not self.violacoes


# --------------------------------------------------------------------------- coleta

def rel(caminho: Path) -> str:
    return caminho.relative_to(RAIZ).as_posix()


def modulo_de(caminho: Path) -> str:
    return caminho.relative_to(SRC).parts[0]


def fontes(pasta: Path, sufixos: tuple[str, ...]) -> list[Path]:
    if not pasta.exists():
        return []
    return sorted(p for p in pasta.rglob("*") if p.suffix in sufixos and ".godot" not in p.parts)


def analisar_funcoes(arquivos: list[Path]) -> dict[Path, tuple[int, list[Funcao]]]:
    import lizard  # importado aqui para que --help funcione sem a dependência

    resultado = {}
    for arquivo in arquivos:
        info = lizard.analyze_file(str(arquivo))
        funcoes = [
            Funcao(f.name, rel(arquivo), f.start_line, f.cyclomatic_complexity,
                   f.end_line - f.start_line + 1, len(f.parameters))
            for f in info.function_list
        ]
        resultado[arquivo] = (info.nloc, funcoes)
    return resultado


def coletar_modulos(analise: dict[Path, tuple[int, list[Funcao]]]) -> dict[str, Modulo]:
    modulos = {nome: Modulo(nome) for nome in ORDEM}
    for arquivo in fontes(SRC, (".cpp", ".hpp")):
        modulo = modulos.setdefault(modulo_de(arquivo), Modulo(modulo_de(arquivo)))
        texto = arquivo.read_text(encoding="utf-8")
        modulo.arquivos.append(arquivo)
        nloc, funcoes = analise[arquivo]
        modulo.nloc += nloc
        modulo.funcoes += funcoes
        modulo.classes += len(CLASSE.findall(texto))
        modulo.abstratas += 1 if ABSTRATA.search(texto) and arquivo.suffix == ".hpp" else 0
        for incluido in INCLUDE_LOCAL.findall(texto) + INCLUDE_SISTEMA.findall(texto):
            alvo = incluido.split("/")[0]
            if alvo != modulo.nome and (SRC / incluido).exists():
                modulo.depende.add(alvo)
    return modulos


def acoplamento(modulos: dict[str, Modulo]) -> dict[str, tuple[int, int, float, float, float]]:
    """Ca, Ce, instabilidade I, abstração A e distância D da sequência principal (Robert C. Martin)."""
    aferente = defaultdict(int)
    for modulo in modulos.values():
        for alvo in modulo.depende:
            aferente[alvo] += 1
    metricas = {}
    for nome, modulo in modulos.items():
        ca, ce = aferente[nome], len(modulo.depende)
        instabilidade = ce / (ca + ce) if ca + ce else 0.0
        abstracao = modulo.abstratas / modulo.classes if modulo.classes else 0.0
        metricas[nome] = (ca, ce, instabilidade, abstracao, abs(abstracao + instabilidade - 1))
    return metricas


def inventario_testes() -> list[dict]:
    cmake = CMAKE_LABD.read_text(encoding="utf-8")
    # O nome pode terminar numa variável (integracao_missao_${missao}): vale o prefixo literal.
    rotulos = dict(re.findall(r"set_tests_properties\((\w+)\S* PROPERTIES[^)]*LABELS \"?([\w;]+)", cmake))
    testes = []
    for arquivo in fontes(TESTES, (".cpp",)):
        texto = arquivo.read_text(encoding="utf-8")
        nome = arquivo.stem
        testes.append({
            "nome": nome,
            "arquivo": rel(arquivo),
            "verificacoes": len(re.findall(r"\bconferir\(", texto)),
            "rotulos": rotulos.get(nome, next((r for t, r in rotulos.items() if t.startswith(nome + "_")), "unidade"))
                       .replace(";", ", "),
            "modulos": sorted({i.split("/")[0] for i in INCLUDE_LOCAL.findall(texto) if (SRC / i).exists()}),
        })
    return testes


# --------------------------------------------------------------------------- fitness functions

def ciclos(modulos: dict[str, Modulo]) -> list[list[str]]:
    """Componentes fortemente conexos com mais de um módulo (Tarjan)."""
    indice, baixo, pilha, na_pilha, saida = {}, {}, [], set(), []

    def visitar(v: str) -> None:
        indice[v] = baixo[v] = len(indice)
        pilha.append(v)
        na_pilha.add(v)
        for w in modulos[v].depende & modulos.keys():
            if w not in indice:
                visitar(w)
                baixo[v] = min(baixo[v], baixo[w])
            elif w in na_pilha:
                baixo[v] = min(baixo[v], indice[w])
        if baixo[v] == indice[v]:
            componente = []
            while True:
                w = pilha.pop()
                na_pilha.discard(w)
                componente.append(w)
                if w == v:
                    break
            if len(componente) > 1:
                saida.append(sorted(componente))

    for v in modulos:
        if v not in indice:
            visitar(v)
    return saida


def procurar(arquivos: list[Path], padrao: re.Pattern, permitido) -> list[str]:
    achados = []
    for arquivo in arquivos:
        for numero, linha in enumerate(arquivo.read_text(encoding="utf-8").splitlines(), 1):
            sem_comentario = linha.split("//")[0]
            if padrao.search(sem_comentario) and not permitido(arquivo):
                achados.append(f"{rel(arquivo)}:{numero}: {linha.strip()}")
    return achados


def checar_camadas(modulos: dict[str, Modulo]) -> Checagem:
    violacoes = [
        f"{nome} → {alvo}" for nome, m in modulos.items()
        for alvo in sorted(m.depende - CAMADAS.get(nome, set()))
    ]
    desconhecidos = [f"módulo sem camada definida: {n}" for n in modulos if n not in CAMADAS]
    return Checagem("Camadas", "Dependências só no sentido nucleo ← processo/laboratorio/sessao/vt ← protocolo ← app", violacoes + desconhecidos)


def checar_nucleo_puro() -> Checagem:
    violacoes = []
    for arquivo in fontes(SRC / "nucleo", (".cpp", ".hpp")):
        texto = arquivo.read_text(encoding="utf-8")
        violacoes += [
            f"{rel(arquivo)}: <{h}>" for h in INCLUDE_SISTEMA.findall(texto)
            if ("/" in h or h.endswith((".h", ".hpp"))) and not h.startswith("nucleo/")
        ]
        violacoes += [f"{rel(arquivo)}: \"{h}\"" for h in INCLUDE_LOCAL.findall(texto) if not h.startswith("nucleo/")]
    return Checagem("Núcleo puro", "nucleo inclui só a biblioteca padrão C++ e a si mesmo", violacoes)


def checar_limites(analise: dict[Path, tuple[int, list[Funcao]]]) -> list[Checagem]:
    funcoes = [f for _, lista in analise.values() for f in lista]
    ccn = [f"{f.arquivo}:{f.linha} {f.nome} = {f.ccn}" for f in funcoes if f.ccn > LIMITE_CCN]
    tamanho = [f"{f.arquivo}:{f.linha} {f.nome} = {f.linhas} linhas" for f in funcoes if f.linhas > LIMITE_LINHAS]
    parametros = [f"{f.arquivo}:{f.linha} {f.nome} = {f.parametros}" for f in funcoes if f.parametros > LIMITE_PARAMETROS]
    arquivos = [
        f"{rel(a)} = {n}" for a in analise
        if (n := len(a.read_text(encoding="utf-8").splitlines())) > LIMITE_ARQUIVO
    ]
    return [
        Checagem("Complexidade ciclomática", f"≤ {LIMITE_CCN} por função (C++ e GDScript)", ccn),
        Checagem("Tamanho de função", f"≤ {LIMITE_LINHAS} linhas", tamanho),
        Checagem("Parâmetros", f"≤ {LIMITE_PARAMETROS} por função", parametros),
        Checagem("Tamanho de arquivo", f"≤ {LIMITE_ARQUIVO} linhas", arquivos),
    ]


def linhas_lidas(passo: dict) -> list[str]:
    """As linhas que o jogador lê de um passo de preparação: o texto de um .txt ou o que o
    .bash_aliases imprime. Registros (.log) ficam de fora, porque grep confere linha a linha."""
    destino = (passo.get("comando") or [""])[-1]
    texto = passo.get("entrada", "")
    if destino.endswith(".bash_aliases"):
        impresso = re.findall(r"printf '(.*)'", texto)
        texto = re.sub(r"\\033\[[0-9;]*m", "", "".join(impresso)).replace("\\n", "\n")
    elif not destino.endswith(".txt"):
        return []
    return texto.splitlines()


def checar_textos_missao() -> Checagem:
    violacoes = []
    for arquivo in sorted(MISSOES.glob("*.json")):
        for i, passo in enumerate(json.loads(arquivo.read_text(encoding="utf-8")).get("preparacao", [])):
            violacoes += [f"{rel(arquivo)} preparacao[{i}]: {len(l)} colunas: {l.strip()[:30]}…"
                          for l in linhas_lidas(passo) if len(l) > LIMITE_COLUNAS]
    return Checagem("Textos de missão", f"Linhas dos .txt e do recado inicial ≤ {LIMITE_COLUNAS} colunas", violacoes)


def checar_testes_por_modulo(testes: list[dict]) -> Checagem:
    cobertos = {m for t in testes for m in t["modulos"]}
    faltando = [f"{m} não é incluído por nenhum teste" for m in ORDEM if m not in cobertos]
    return Checagem("Testes por módulo", "Todo módulo é exercitado por pelo menos um teste", faltando)


def fitness(modulos, analise, testes) -> list[Checagem]:
    codigo = fontes(SRC, (".cpp", ".hpp"))
    return [
        checar_camadas(modulos),
        Checagem("Sem ciclos", "Nenhum ciclo entre módulos", [" ↔ ".join(c) for c in ciclos(modulos)]),
        checar_nucleo_puro(),
        Checagem("Sem shell (ADR 0005)", "Nada de system() ou popen()", procurar(codigo, CHAMADA_SHELL, lambda a: False)),
        Checagem("Processos só no adaptador", "fork/exec só em src/processo",
                 procurar(codigo, CHAMADA_PROCESSO, lambda a: modulo_de(a) == "processo")),
        Checagem("Podman num só lugar", "A linha de comando do Podman só existe em laboratorio/comando_podman.*",
                 procurar(codigo, re.compile(r'"podman"'), lambda a: a.stem == "comando_podman")),
        *checar_limites(analise),
        checar_testes_por_modulo(testes),
        checar_textos_missao(),
    ]


# --------------------------------------------------------------------------- HTML

VERDE, CLARO, FUNDO, CARTAO, LINHA, TEXTO, APAGADO = "#85C78A", "#D5E9C2", "#0C1612", "#13221B", "#2A4034", "#E3EFDC", "#93A898"
OK_COR, FALHA_COR = "#7BCF89", "#E07A6E"

CSS = f"""
:root {{ color-scheme: dark; }}
* {{ box-sizing: border-box; }}
body {{ margin: 0; background: {FUNDO}; color: {TEXTO}; font: 15px/1.5 ui-monospace, "JetBrains Mono", Menlo, Consolas, monospace; }}
main {{ max-width: 1120px; margin: 0 auto; padding: 32px 20px 64px; }}
h1 {{ color: {VERDE}; font-size: 26px; margin: 0 0 4px; letter-spacing: .04em; }}
h2 {{ color: {VERDE}; font-size: 17px; margin: 40px 0 12px; border-bottom: 1px solid {LINHA}; padding-bottom: 6px; }}
p.sub {{ color: {APAGADO}; margin: 0 0 24px; }}
.tiles {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(150px, 1fr)); gap: 12px; }}
.tile {{ background: {CARTAO}; border: 1px solid {LINHA}; border-radius: 8px; padding: 14px; }}
.tile b {{ display: block; font-size: 26px; color: {CLARO}; }}
.tile span {{ color: {APAGADO}; font-size: 13px; }}
table {{ width: 100%; border-collapse: collapse; background: {CARTAO}; border-radius: 8px; overflow: hidden; }}
th, td {{ text-align: left; padding: 8px 10px; border-bottom: 1px solid {LINHA}; vertical-align: top; }}
th {{ color: {APAGADO}; font-weight: normal; font-size: 13px; }}
td.num {{ text-align: right; font-variant-numeric: tabular-nums; }}
.ok {{ color: {OK_COR}; }} .falha {{ color: {FALHA_COR}; }}
.grade {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(340px, 1fr)); gap: 16px; }}
.cartao {{ background: {CARTAO}; border: 1px solid {LINHA}; border-radius: 8px; padding: 14px; }}
.cartao h3 {{ margin: 0 0 8px; font-size: 14px; color: {CLARO}; font-weight: normal; }}
.nota {{ color: {APAGADO}; font-size: 13px; margin: 8px 0 0; }}
svg {{ width: 100%; height: auto; display: block; margin: 0 auto; }}
svg text {{ fill: {APAGADO}; font: 12px ui-monospace, Menlo, monospace; }}
svg .rotulo {{ fill: {CLARO}; }}
svg .alvo:hover {{ opacity: .8; }}
code {{ color: {CLARO}; }}
"""


def esc(texto) -> str:
    return html.escape(str(texto))


def tiles(itens: list[tuple[str, str]]) -> str:
    return '<div class="tiles">' + "".join(f'<div class="tile"><b>{esc(v)}</b><span>{esc(r)}</span></div>' for v, r in itens) + "</div>"


def svg_camadas(modulos: dict[str, Modulo]) -> str:
    # Nível de cada módulo derivado de CAMADAS (app embaixo, nucleo no alto): módulo novo não quebra o desenho.
    profundidade: dict[str, int] = {}
    for nome in ORDEM:
        profundidade[nome] = 1 + max((profundidade[d] for d in CAMADAS[nome]), default=-1)
    topo = max(profundidade.values())
    niveis = {nome: topo - p for nome, p in profundidade.items()}
    largura, altura, caixa_l, caixa_a = 900, 400, 180, 56
    posicoes, por_nivel = {}, defaultdict(list)
    for nome in ORDEM:
        por_nivel[niveis[nome]].append(nome)
    for nivel, nomes in por_nivel.items():
        for i, nome in enumerate(nomes):
            x = (i + 1) * largura / (len(nomes) + 1) - caixa_l / 2
            posicoes[nome] = (x, 20 + nivel * 100)
    partes = [f'<svg viewBox="0 0 {largura} {altura}" style="max-width:{largura}px" role="img" aria-label="Diagrama de camadas do labd">',
              f'<defs><marker id="seta" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0L10,5L0,10z" fill="{APAGADO}"/></marker></defs>']
    for nome, m in modulos.items():
        x1, y1 = posicoes[nome]
        for alvo in sorted(m.depende):
            if alvo in posicoes:
                x2, y2 = posicoes[alvo]
                partes.append(f'<line x1="{x1 + caixa_l / 2}" y1="{y1 + caixa_a}" x2="{x2 + caixa_l / 2}" y2="{y2}" stroke="{APAGADO}" stroke-width="1.5" marker-end="url(#seta)"/>')
    for nome, (x, y) in posicoes.items():
        m = modulos[nome]
        partes.append(f'<g class="alvo"><title>{esc(nome)}: {esc(DESCRICAO[nome])} · {m.nloc} linhas, {len(m.funcoes)} funções</title>'
                      f'<rect x="{x}" y="{y}" width="{caixa_l}" height="{caixa_a}" rx="6" fill="{FUNDO}" stroke="{VERDE}" stroke-width="1.5"/>'
                      f'<text class="rotulo" x="{x + caixa_l / 2}" y="{y + 24}" text-anchor="middle">{esc(nome)}</text>'
                      f'<text x="{x + caixa_l / 2}" y="{y + 42}" text-anchor="middle">{m.nloc} linhas · {len(m.funcoes)} funções</text></g>')
    partes.append("</svg>")
    return "".join(partes)


def svg_barras(rotulos: list[str], valores: list[int], dica: str, limite_idx: int | None = None) -> str:
    largura, altura, base, esquerda = 420, 220, 180, 36
    maximo = max(valores) or 1
    passo = (largura - esquerda - 10) / len(valores)
    partes = [f'<svg viewBox="0 0 {largura} {altura}" role="img" aria-label="{esc(dica)}">',
              f'<line x1="{esquerda}" y1="{base}" x2="{largura - 10}" y2="{base}" stroke="{LINHA}"/>']
    for i, (rotulo, valor) in enumerate(zip(rotulos, valores)):
        h = (base - 24) * valor / maximo
        x = esquerda + i * passo + 6
        w = passo - 12
        cor = FALHA_COR if limite_idx is not None and i >= limite_idx and valor else VERDE
        partes.append(f'<g class="alvo"><title>{esc(rotulo)}: {valor} {esc(dica)}</title>'
                      f'<path d="M{x},{base} V{base - h + 4 if h > 4 else base - h} Q{x},{base - h} {x + 4},{base - h} H{x + w - 4} Q{x + w},{base - h} {x + w},{base - h + 4 if h > 4 else base - h} V{base} Z" fill="{cor}"/>'
                      f'<rect x="{x - 6}" y="20" width="{passo}" height="{base - 20}" fill="transparent"/></g>'
                      f'<text x="{x + w / 2}" y="{base - h - 6}" text-anchor="middle" class="rotulo">{valor}</text>'
                      f'<text x="{x + w / 2}" y="{base + 18}" text-anchor="middle">{esc(rotulo)}</text>')
    partes.append("</svg>")
    return "".join(partes)


def svg_sequencia(metricas: dict) -> str:
    lado, esquerda, topo, folga = 240, 44, 14, 12
    largura, altura = esquerda + lado + 120, topo + lado + 44
    partes = [f'<svg viewBox="0 0 {largura} {altura}" style="max-width:{largura}px" role="img" aria-label="Abstração versus instabilidade">',
              f'<rect x="{esquerda}" y="{topo}" width="{lado}" height="{lado}" fill="none" stroke="{LINHA}"/>',
              f'<line x1="{esquerda}" y1="{topo}" x2="{esquerda + lado}" y2="{topo + lado}" stroke="{APAGADO}" stroke-dasharray="4 4"/>',
              f'<text x="{esquerda + lado / 2}" y="{topo + lado + 34}" text-anchor="middle">instabilidade I →</text>',
              f'<text x="16" y="{topo + lado / 2}" transform="rotate(-90 16 {topo + lado / 2})" text-anchor="middle">abstração A →</text>',
              f'<text x="{esquerda}" y="{topo + lado + 16}" text-anchor="middle">0</text>',
              f'<text x="{esquerda + lado}" y="{topo + lado + 16}" text-anchor="middle">1</text>']
    util = lado - 2 * folga
    for nome, (ca, ce, inst, abst, dist) in metricas.items():
        cx, cy = esquerda + folga + inst * util, topo + folga + (1 - abst) * util
        partes.append(f'<g class="alvo"><title>{esc(nome)}: I={inst:.2f}, A={abst:.2f}, D={dist:.2f} (Ca={ca}, Ce={ce})</title>'
                      f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="6" fill="{VERDE}" stroke="{CARTAO}" stroke-width="2"/></g>'
                      f'<text class="rotulo" x="{cx + 10:.1f}" y="{cy + 4:.1f}">{esc(nome)}</text>')
    partes.append("</svg>")
    return "".join(partes)


def svg_historico(historico: list[dict], chave: str, dica: str) -> str:
    if len(historico) < 2:
        return f'<p class="nota">O gráfico de {esc(dica)} aparece a partir do segundo registro do histórico.</p>'
    largura, altura, esquerda, base = 420, 200, 40, 170
    valores = [h[chave] for h in historico]
    maximo = max(valores) or 1
    passo = (largura - esquerda - 20) / (len(valores) - 1)
    pontos = [(esquerda + i * passo, base - (base - 20) * v / maximo) for i, v in enumerate(valores)]
    caminho = " ".join(f"{'M' if i == 0 else 'L'}{x:.1f},{y:.1f}" for i, (x, y) in enumerate(pontos))
    partes = [f'<svg viewBox="0 0 {largura} {altura}" role="img" aria-label="{esc(dica)} ao longo do tempo">',
              f'<line x1="{esquerda}" y1="{base}" x2="{largura - 20}" y2="{base}" stroke="{LINHA}"/>',
              f'<path d="{caminho}" fill="none" stroke="{VERDE}" stroke-width="2"/>']
    for (x, y), registro in zip(pontos, historico):
        partes.append(f'<g class="alvo"><title>{esc(registro["data"])}: {registro[chave]} {esc(dica)}</title>'
                      f'<circle cx="{x}" cy="{y}" r="5" fill="{VERDE}" stroke="{CARTAO}" stroke-width="2"/></g>')
    partes.append(f'<text x="{esquerda}" y="{base + 20}">{esc(historico[0]["data"])}</text>'
                  f'<text x="{largura - 20}" y="{base + 20}" text-anchor="end">{esc(historico[-1]["data"])}</text></svg>')
    return "".join(partes)


def tabela(cabecalho: list[str], linhas: list[list], numericas: set[int] = frozenset()) -> str:
    th = "".join(f"<th>{esc(c)}</th>" for c in cabecalho)
    corpo = "".join(
        "<tr>" + "".join(f'<td class="num">{v}</td>' if i in numericas else f"<td>{v}</td>" for i, v in enumerate(linha)) + "</tr>"
        for linha in linhas
    )
    return f"<table><thead><tr>{th}</tr></thead><tbody>{corpo}</tbody></table>"


def secao_fitness(checagens: list[Checagem]) -> str:
    linhas = []
    for c in checagens:
        estado = '<span class="ok">✓ passa</span>' if c.ok else f'<span class="falha">✗ {len(c.violacoes)} violação(ões)</span>'
        detalhe = "<br>".join(esc(v) for v in c.violacoes[:8]) or "—"
        linhas.append([esc(c.nome), esc(c.regra), estado, detalhe])
    return tabela(["Fitness function", "Regra", "Estado", "Violações"], linhas)


def distribuicao_ccn(funcoes: list[Funcao]) -> tuple[list[str], list[int]]:
    faixas = [("1–2", 1, 2), ("3–5", 3, 5), ("6–10", 6, 10), ("11–15", 11, 15), (">15", 16, 10**6)]
    return [f[0] for f in faixas], [sum(1 for f in funcoes if a <= f.ccn <= b) for _, a, b in faixas]


def montar_html(modulos, metricas, checagens, testes, funcoes_cpp, funcoes_gd, historico) -> str:
    todas = funcoes_cpp + funcoes_gd
    media = sum(f.ccn for f in todas) / len(todas) if todas else 0
    passaram = sum(c.ok for c in checagens)
    verificacoes = sum(t["verificacoes"] for t in testes)
    rotulos, valores = distribuicao_ccn(todas)
    linhas_modulos = [
        [f"<code>{esc(n)}</code><br><span class='nota'>{esc(DESCRICAO.get(n, ''))}</span>", len(m.arquivos), m.nloc, len(m.funcoes),
         f"{(sum(f.ccn for f in m.funcoes) / len(m.funcoes)) if m.funcoes else 0:.1f}", max((f.ccn for f in m.funcoes), default=0),
         metricas[n][0], metricas[n][1], f"{metricas[n][2]:.2f}", f"{metricas[n][3]:.2f}", f"{metricas[n][4]:.2f}"]
        for n, m in modulos.items()
    ]
    top = sorted(todas, key=lambda f: (-f.ccn, -f.linhas))[:10]
    linhas_top = [[f"<code>{esc(f.nome)}</code>", esc(f"{f.arquivo}:{f.linha}"), f.ccn, f.linhas, f.parametros] for f in top]
    linhas_testes = [[f"<code>{esc(t['nome'])}</code>", esc(t["rotulos"]), esc(", ".join(t["modulos"]) or "—"), t["verificacoes"]] for t in testes]
    gerado = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    return f"""<!DOCTYPE html>
<html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Terminal Heroes — Painel de arquitetura</title><style>{CSS}</style></head>
<body><main>
<h1>TERMINAL HEROES // PAINEL DE ARQUITETURA</h1>
<p class="sub">Gerado por <code>tools/painel/gerar.py</code> em {esc(gerado)}. Fitness functions do <a href="../adr/0007-arquitetura-hexagonal-e-fitness.md" style="color:{VERDE}">ADR 0007</a>.</p>
{tiles([(f"{passaram}/{len(checagens)}", "fitness functions passando"), (str(len(modulos)), "módulos do labd"),
        (str(sum(m.nloc for m in modulos.values())), "linhas de código (labd)"), (str(len(todas)), "funções (C++ e GDScript)"),
        (f"{media:.1f}", "complexidade média"), (str(max((f.ccn for f in todas), default=0)), f"complexidade máxima (limite {LIMITE_CCN})"),
        (str(len(testes)), "suítes de teste"), (str(verificacoes), "verificações nos testes")])}
<h2>Fitness functions</h2>
{secao_fitness(checagens)}
<h2>Camadas e dependências</h2>
<div class="grade"><div class="cartao"><h3>Quem depende de quem (setas apontam para a dependência)</h3>{svg_camadas(modulos)}
<p class="nota">Portas (interfaces) ficam em <code>nucleo</code>; <code>processo</code> e <code>laboratorio</code> não se conhecem; só <code>app</code> junta tudo.</p></div>
<div class="cartao"><h3>Abstração × instabilidade (sequência principal)</h3>{svg_sequencia(metricas)}
<p class="nota">Quanto mais perto da diagonal, melhor o equilíbrio entre estabilidade e abstração. D = |A + I − 1|.</p></div></div>
<h2>Módulos</h2>
{tabela(["Módulo", "Arquivos", "Linhas", "Funções", "CCN médio", "CCN máx", "Ca", "Ce", "I", "A", "D"], linhas_modulos, set(range(1, 11)))}
<h2>Complexidade</h2>
<div class="grade"><div class="cartao"><h3>Funções por faixa de complexidade ciclomática</h3>{svg_barras(rotulos, valores, "funções", 4)}
<p class="nota">Faixa em vermelho: acima do limite de {LIMITE_CCN}.</p></div>
<div class="cartao"><h3>Histórico: verificações nos testes</h3>{svg_historico(historico, "verificacoes", "verificações")}</div></div>
<h3 style="margin-top:20px;font-weight:normal;color:{CLARO}">As 10 funções mais complexas</h3>
{tabela(["Função", "Local", "CCN", "Linhas", "Parâmetros"], linhas_top, {2, 3, 4})}
<h2>Testes</h2>
{tabela(["Suíte", "Rótulos (CTest)", "Módulos exercitados", "Verificações"], linhas_testes, {3})}
<p class="nota">Rode com <code>ctest --test-dir build -L unidade</code>, <code>-L integracao</code> ou <code>-L fumaca</code>. O teste <code>integracao_podman</code> usa o Podman real e é ignorado (código 77) onde ele não existe.</p>
</main></body></html>
"""


# --------------------------------------------------------------------------- main

def registrar_historico(modulos, todas, testes) -> list[dict]:
    historico = json.loads(HISTORICO.read_text(encoding="utf-8")) if HISTORICO.exists() else []
    hoje = dt.date.today().isoformat()
    registro = {
        "data": hoje,
        "linhas": sum(m.nloc for m in modulos.values()),
        "funcoes": len(todas),
        "ccn_medio": round(sum(f.ccn for f in todas) / len(todas), 2) if todas else 0,
        "verificacoes": sum(t["verificacoes"] for t in testes),
    }
    historico = [h for h in historico if h["data"] != hoje] + [registro]
    HISTORICO.write_text(json.dumps(historico, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return historico


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--checar", action="store_true", help="só roda as fitness functions")
    args = parser.parse_args()
    try:
        import lizard  # noqa: F401
    except ImportError:
        print("lizard não instalado (pip install lizard==1.26.1): fitness functions ignoradas")
        return 77

    arquivos_cpp = fontes(SRC, (".cpp", ".hpp")) + fontes(TESTES, (".cpp", ".hpp"))
    arquivos_gd = fontes(GODOT, (".gd",))
    analise = analisar_funcoes(arquivos_cpp + arquivos_gd)
    modulos = coletar_modulos(analise)
    testes = inventario_testes()
    checagens = fitness(modulos, analise, testes)

    for c in checagens:
        print(f"{'ok   ' if c.ok else 'FALHA'} {c.nome}: {c.regra}")
        for v in c.violacoes:
            print(f"      {v}")
    falhou = not all(c.ok for c in checagens)
    if args.checar:
        return 1 if falhou else 0

    funcoes_cpp = [f for a in arquivos_cpp for f in analise[a][1]]
    funcoes_gd = [f for a in arquivos_gd for f in analise[a][1]]
    PAINEL.mkdir(parents=True, exist_ok=True)
    historico = registrar_historico(modulos, funcoes_cpp + funcoes_gd, testes)
    pagina = montar_html(modulos, acoplamento(modulos), checagens, testes, funcoes_cpp, funcoes_gd, historico)
    (PAINEL / "arquitetura.html").write_text(pagina, encoding="utf-8")
    print(f"painel gravado em {rel(PAINEL / 'arquitetura.html')}")
    return 1 if falhou else 0


if __name__ == "__main__":
    sys.exit(main())
