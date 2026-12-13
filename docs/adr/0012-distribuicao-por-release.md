# 0012. Distribuição por release no GitHub, com um instalador que também atualiza

- **Status:** proposto
- **Data:** 2026-12-09

## Contexto

Para jogar era preciso o editor da Godot, GCC, CMake e Zig para compilar o labd, e construir a imagem do laboratório na máquina do jogador (no Windows, dentro do WSL). O plano mestre pede que "o jogador final não precise instalar ferramentas de compilação ou o editor da Godot para jogar".

## Decisão

- Uma tag `v*` dispara `.github/workflows/release.yml`, que publica num release do GitHub:
  - o jogo exportado pela Godot (`terminal-heroes-windows.zip` e `terminal-heroes-linux.zip`, executável com o pacote embutido, sem os testes);
  - o labd portátil (`labd-linux-x86_64`, opção `TH_LABD_PORTATIL`: libghostty-vt, libstdc++ e libgcc embutidas; só depende da libc);
  - a imagem do laboratório (`lab-debian.tar.gz`, de `podman save`);
  - os instaladores e um `SHA256SUMS` com tudo.
- Instalar e atualizar são o mesmo comando. `instalar.sh` (Linux) e `instalar.ps1` (Windows, chamado por `Instalar-Terminal-Heroes.cmd`) buscam o release mais novo, conferem o sha256 de cada arquivo e só baixam o que mudou: o jogo, o labd e a imagem guardam cada um o seu hash. A parte Linux (`instalar-labd.sh`) é a mesma nos dois sistemas; no Windows ela roda dentro do WSL e baixa direto no disco do Linux.
- O instalador não pede root para o jogo. Só usa `sudo apt-get` para instalar o Podman e o que ele precisa, uma vez, e recusa rodar como root. No Windows, se não houver WSL, chama `wsl --install` (que pede permissão de administrador) e para, pedindo para criar o usuário do Linux.
- O jogo exportado procura o labd em `~/.local/share/terminal-heroes/labd` (Linux) ou nesse mesmo caminho dentro do WSL (Windows, [ADR 0011](0011-labd-no-wsl.md)). No menu, ele pergunta ao GitHub qual é o release mais novo e só avisa; quem atualiza é o instalador.
- Atalhos "Terminal Heroes" e "Atualizar Terminal Heroes" ficam no menu de aplicativos (Linux) ou na área de trabalho e no menu Iniciar (Windows).
- A pré-release `dev-main` é publicada para Linux e Windows quando o CI da `main` passa. Ela contém a revisão testada em `revisao.txt`. Use `--main` no instalador Linux ou `Instalar-Terminal-Heroes-Dev.cmd` no Windows. O atalho Windows de atualização acompanha esse canal e o instalador reaproveita a distribuição WSL escolhida. As tags `v*` publicam o canal estável.
- O comando `th` atualiza o canal escolhido e abre o jogo. Em `th jogar`, abre diretamente a cópia local. O instalador reaproveita a imagem pelo hash do pacote e pela identidade da imagem no Podman. O arquivo `imagem-lab.txt` registra a tag usada pelo `labd`.

## Alternativas consideradas

- **Imagem num registry (ghcr.io):** `podman pull` baixaria só as camadas que mudaram, mas o laboratório deixaria de funcionar com uma cópia local do release e o registry vira mais um serviço. Fica como evolução, se a imagem crescer.
- **AppImage, Flatpak, MSI:** empacotam bem o jogo, mas não resolvem o Podman nem o WSL, que são a parte difícil. O script resolve as duas coisas com o mesmo código.
- **Atualizar de dentro do jogo:** o jogo teria que trocar o próprio executável e mexer no WSL. Avisar e deixar o instalador fazer é mais simples e mais fácil de auditar.

## Consequências

- O jogador só precisa do Podman (Linux) ou do WSL 2 (Windows). O resto chega pronto.
- O instalador do Windows fica em ASCII: o PowerShell 5.1 lê scripts sem BOM como ANSI. O release confere isso, a sintaxe do PowerShell e o shellcheck dos scripts.
- `tools/windows/preparar.cmd` continua para quem desenvolve e quer o labd compilado do repositório.
- Quem desenvolve no Linux pode usar `bash tools/instalador/jogar-dev.sh --atualizar` para atualizar a `main`, recompilar e jogar. O script só aceita fast-forward e usa o cache da compilação, da importação e da imagem do laboratório.
- Publicar uma versão é mudar `config/version` no `project.godot` (e o `VERSION` do CMake), fazer o merge e criar a tag; o release confere que a tag bate com a versão.
