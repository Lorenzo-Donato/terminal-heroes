"""Regressão contra labd/Ghostty e Podman rootless reais; somente campanhas aleatórias.

Uso: python3 tools/ci/testar_isolamento_saves.py /caminho/do/labd
O chamador deve fornecer armazenamento Podman descartável fora do CI.
"""
import json
import os
import secrets
import selectors
import subprocess
import sys
import tarfile
import tempfile
import time
from pathlib import Path


def podman(*args, check=True):
    return subprocess.run(["podman", *args], check=check, capture_output=True, text=True, timeout=40)


class Cliente:
    def __init__(self, labd, campanha):
        self.erros = tempfile.TemporaryFile()
        self.processo = subprocess.Popen(
            [labd, "servir", "--campanha", campanha], stdin=subprocess.PIPE,
            stdout=subprocess.PIPE, stderr=self.erros)
        self.buffer = b""
        self.selector = selectors.DefaultSelector()
        self.selector.register(self.processo.stdout, selectors.EVENT_READ)

    def enviar(self, **pedido):
        self.processo.stdin.write((json.dumps(pedido) + "\n").encode())
        self.processo.stdin.flush()

    def esperar(self, tipo, prazo=90):
        fim = time.monotonic() + prazo
        while time.monotonic() < fim:
            while b"\n" in self.buffer:
                linha, self.buffer = self.buffer.split(b"\n", 1)
                resposta = json.loads(linha)
                if resposta["tipo"] == "erro" and tipo != "erro":
                    raise AssertionError(resposta)
                if resposta["tipo"] == tipo:
                    return resposta
            if self.selector.select(timeout=0.2):
                bloco = os.read(self.processo.stdout.fileno(), 1 << 20)
                if not bloco:
                    raise AssertionError("labd encerrou antes da resposta")
                self.buffer += bloco
        raise AssertionError(f"prazo esgotado: {tipo}")

    def abrir(self):
        self.enviar(tipo="ola", versao=1)
        self.esperar("ola")
        self.enviar(tipo="abrir_sessao", missao="who-am-i", colunas=80, linhas=24)
        return self.esperar("sessao_aberta")["sessao"]

    def comando(self, sessao, texto):
        self.enviar(tipo="teclar", sessao=sessao, texto=texto)
        self.enviar(tipo="teclar", sessao=sessao, tecla="Enter")

    def fechar(self):
        if self.processo.stdin and not self.processo.stdin.closed:
            self.processo.stdin.close()
        try:
            self.processo.wait(timeout=20)
        except subprocess.TimeoutExpired:
            self.processo.kill()
            self.processo.wait(timeout=5)
            raise AssertionError("labd não encerrou após EOF")
        finally:
            self.processo.stdout.close()
            self.selector.close()
            self.erros.close()


def checkpoint(labd, acao, campanha, *args, check=True):
    return subprocess.run([labd, "campanha", acao, campanha, *args], check=check,
                          capture_output=True, text=True, timeout=90)


def salvar_arquivos(labd, campanha, nome, estado):
    arquivo = Path(estado) / "terminal-heroes-checkpoints" / f"{nome}.tar"
    podman("exec", nome, "chmod", "640", "/home/penguin/resposta.txt")
    podman("exec", nome, "setfacl", "-m", "u:visitante:r", "/home/penguin/resposta.txt")
    podman("exec", nome, "ln", "-s", "/etc/passwd", "/home/penguin/usuarios")
    podman("exec", nome, "rm", "/home/penguin/.profile")
    checkpoint(labd, "salvar", campanha, "who-am-i")
    assert arquivo.stat().st_mode & 0o777 == 0o600
    podman("exec", nome, "truncate", "-s", "33M", "/home/penguin/grande")
    assert checkpoint(labd, "salvar", campanha, "who-am-i", check=False).returncode != 0
    return arquivo


def conferir_recuperacao(nome):
    assert podman("exec", nome, "cat", "/home/penguin/resposta.txt").stdout.strip() == "aurora"
    assert podman("exec", nome, "stat", "-c", "%u:%g:%a", "/home/penguin/resposta.txt").stdout.strip() == "1000:1000:640"
    assert "user:visitante:r--" in podman("exec", nome, "getfacl", "/home/penguin/resposta.txt").stdout
    assert podman("exec", nome, "readlink", "/home/penguin/usuarios").stdout.strip() == "/etc/passwd"
    assert podman("exec", nome, "test", "-e", "/home/penguin/.profile", check=False).returncode == 1
    assert podman("exec", nome, "test", "-e", "/home/penguin/grande", check=False).returncode == 1


def conferir_checkpoint_automatico(cliente, sessao, nome, estado):
    arquivo = Path(estado) / "terminal-heroes-checkpoints" / f"{nome}.tar"
    podman("exec", nome, "truncate", "-s", "33M", "/home/penguin/grande")
    cliente.enviar(tipo="validar", missao="who-am-i", sessao=sessao)
    resposta = cliente.esperar("validacao")
    assert all(resposta["objetivos"]) and not resposta["completa"], resposta
    assert resposta.get("checkpoint_pendente"), resposta
    fim = time.monotonic() + 30
    while resposta.get("checkpoint_pendente"):
        assert time.monotonic() < fim, f"falha de captura não foi reportada: {resposta}"
        cliente.enviar(tipo="validar", missao="who-am-i", sessao=sessao)
        resposta = cliente.esperar("validacao")
    assert resposta.get("erro_checkpoint"), resposta
    if arquivo.exists():
        with tarfile.open(arquivo) as anterior:
            assert "home/penguin/grande" not in anterior.getnames()
    podman("exec", nome, "rm", "/home/penguin/grande")
    esperar_checkpoint(cliente, sessao)
    assert arquivo.is_file(), "conclusão chegou antes do checkpoint durável"


def esperar_arquivo(arquivo, caminho, esperado):
    fim = time.monotonic() + 35
    while time.monotonic() < fim:
        if arquivo.exists():
            with tarfile.open(arquivo) as tar:
                try:
                    with tar.extractfile(caminho) as salvo:
                        if salvo.read().strip() == esperado:
                            return
                except KeyError:
                    pass
        time.sleep(0.2)
    raise AssertionError(f"o checkpoint automático não guardou {caminho}")


def conferir_falha_escrita(cliente, sessao, arquivo):
    anterior = arquivo.read_bytes()
    bloqueio = arquivo.with_suffix(".tar.novo")
    bloqueio.mkdir()
    try:
        cliente.comando(sessao, "echo recuperado > apos-falha.txt")
        cliente.esperar("falha_autosave", prazo=35)
        assert arquivo.read_bytes() == anterior, "falha de publicação alterou a captura anterior"
    finally:
        bloqueio.rmdir()
    esperar_arquivo(arquivo, "home/penguin/apos-falha.txt", b"recuperado")


def esperar_checkpoint(cliente, sessao=0):
    fim = time.monotonic() + 90
    pedido = {"tipo": "validar", "missao": "who-am-i"}
    if sessao:
        pedido["sessao"] = sessao
    while True:
        cliente.enviar(**pedido)
        resposta = cliente.esperar("validacao")
        if resposta["completa"]:
            assert "erro_checkpoint" not in resposta, resposta
            return
        assert all(resposta["objetivos"]) and time.monotonic() < fim, resposta


def main(labd, estado):
    campanhas = [secrets.token_hex(16) for _ in range(3)]
    nomes = [f"th-c-{c}-who-am-i" for c in campanhas]
    arquivos = [Path(estado) / "terminal-heroes-checkpoints" / f"{nome}.tar" for nome in nomes]
    clientes = []

    def cliente(indice):
        novo = Cliente(labd, campanhas[indice])
        clientes.append(novo)
        return novo

    try:
        a, b = cliente(0), cliente(1)
        sessao_a, sessao_b = a.abrir(), b.abrir()
        b.comando(sessao_b, "echo parcial > rascunho.txt")
        esperar_arquivo(arquivos[1], "home/penguin/rascunho.txt", b"parcial")
        b.processo.kill()  # só a captura anterior pode sobreviver
        b.fechar()
        clientes.remove(b)
        podman("stop", "--time=0", nomes[1])
        b = cliente(1)
        sessao_b = b.abrir()
        assert podman("exec", nomes[1], "cat", "/home/penguin/rascunho.txt").stdout.strip() == "parcial"
        conferir_falha_escrita(b, sessao_b, arquivos[1])
        a.comando(sessao_a, "echo aurora > resposta.txt; whoami > identidade.txt; id -u > uid.txt")
        fim = time.monotonic() + 30
        while podman("exec", nomes[0], "test", "-f", "/home/penguin/uid.txt", check=False).returncode:
            assert time.monotonic() < fim, "comando não chegou ao PTY"
            time.sleep(0.1)
        conferir_checkpoint_automatico(a, sessao_a, nomes[0], estado)
        a.comando(sessao_a, "echo depois > apos-a-entrega.txt")
        esperar_arquivo(arquivos[0], "home/penguin/apos-a-entrega.txt", b"depois")
        b.enviar(tipo="validar", missao="who-am-i")
        assert not b.esperar("validacao")["completa"], "B herdou a conquista de A"
        assert podman("exec", nomes[1], "test", "-e", "/home/penguin/resposta.txt", check=False).returncode == 1
        duplicado = cliente(0)
        assert duplicado.processo.wait(timeout=10) != 0, "duas instâncias aceitaram a mesma campanha"
        duplicado.fechar()
        clientes.remove(duplicado)
        a.fechar()
        clientes.remove(a)
        podman("stop", "--time=0", nomes[0])
        a = cliente(0)
        a.abrir()
        assert podman("exec", nomes[0], "cat", "/home/penguin/resposta.txt").stdout.strip() == "aurora"
        assert podman("exec", nomes[0], "cat", "/home/penguin/apos-a-entrega.txt").stdout.strip() == "depois"
        c = cliente(2)  # nova campanha: substituição de um slot
        c.abrir()
        assert podman("exec", nomes[2], "test", "-e", "/home/penguin/resposta.txt", check=False).returncode == 1
        b.enviar(tipo="reiniciar", missao="who-am-i")
        b.esperar("missao_reiniciada")
        assert podman("exec", nomes[0], "cat", "/home/penguin/resposta.txt").stdout.strip() == "aurora", "reset de B afetou A"
        ocupado = subprocess.run([labd, "campanha", "remover", campanhas[1]], capture_output=True, timeout=15)
        assert ocupado.returncode != 0, "descarte aceitou campanha em uso"
        assert podman("container", "exists", nomes[1], check=False).returncode == 0
        b.fechar()
        clientes.remove(b)
        for _ in range(2):  # idempotente, inclusive após o contêiner já ter sido removido
            subprocess.run([labd, "campanha", "remover", campanhas[1]], check=True, capture_output=True, timeout=60)
        assert podman("container", "exists", nomes[1], check=False).returncode == 1
        assert podman("exec", nomes[0], "cat", "/home/penguin/resposta.txt").stdout.strip() == "aurora", "descarte de B afetou A"
        a.fechar()
        clientes.remove(a)
        arquivo = salvar_arquivos(labd, campanhas[0], nomes[0], estado)
        podman("stop", "--time=0", nomes[0])
        a = cliente(0)
        a.abrir()
        conferir_recuperacao(nomes[0])
        esperar_checkpoint(a)
        a.fechar()
        clientes.remove(a)
        # Interrupção depois de criar o contêiner, antes de confirmar a recuperação.
        marcador = arquivo.with_suffix(".restaurando")
        marcador.write_text("1")
        podman("exec", nomes[0], "rm", "/home/penguin/resposta.txt")
        a = cliente(0)
        a.abrir()
        conferir_recuperacao(nomes[0])
        assert not marcador.exists()
        a.fechar()
        clientes.remove(a)
        # O reset já foi registrado no disco, mas o processo caiu antes de limpar o laboratório.
        reinicio = arquivo.with_suffix(".reiniciando")
        reinicio.write_text("1")
        a = cliente(0)
        a.abrir()
        assert not reinicio.exists() and not arquivo.exists()
        assert podman("exec", nomes[0], "test", "-e", "/home/penguin/resposta.txt", check=False).returncode == 1
        a.enviar(tipo="reiniciar", missao="who-am-i")
        a.esperar("missao_reiniciada")
        assert not arquivo.exists(), "reset deve apagar o checkpoint anterior"
        a.fechar()
        clientes.remove(a)
        checkpoint(labd, "salvar", campanhas[0], "who-am-i")
        c.fechar()
        clientes.remove(c)
        identidade = podman("inspect", "--format={{.Id}}", nomes[2]).stdout.strip()
        podman("stop", "--time=0", nomes[2])
        c = cliente(2)
        c.enviar(tipo="ola", versao=1)
        c.esperar("ola")
        c.enviar(tipo="abrir_sessao", missao="who-am-i", colunas=80, linhas=24)
        assert "restoration unavailable" in c.esperar("erro")["motivo"]
        assert podman("inspect", "--format={{.Id}}", nomes[2]).stdout.strip() == identidade
        checkpoint(labd, "remover", campanhas[0])
        assert not arquivo.exists(), "descarte deve remover o checkpoint"
        print("isolamento: slots, reset, descarte, checkpoint e recuperação passaram")
    finally:
        for item in clientes:
            item.fechar()
        for nome in nomes:
            podman("rm", "--force", "--time=0", nome, check=False)
        for campanha in campanhas:
            podman("rm", "--force", "--time=0", f"th-c-{campanha}-verificacao-who-am-i", check=False)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="th-checkpoints-") as estado:
        os.environ["XDG_STATE_HOME"] = estado
        main(sys.argv[1], estado)
