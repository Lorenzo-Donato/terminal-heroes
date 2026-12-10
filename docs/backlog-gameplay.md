# Backlog — Gameplay First

Ideias e prioridades anotadas depois do primeiro teste completo do jogo no Windows (9/12/2026). Direção: mecânicas e jogabilidade antes do visual. O roadmap formal continua em [roadmap.md](roadmap.md); este arquivo guarda o que ainda é ideia ou prioridade e vira marco quando amadurecer.

## Checklist

- [ ] Feedback imediato ao concluir objetivos e missões (primeira versão: aviso por objetivo e comemoração no fim; falta som e reação do mundo)
- [ ] Engine de contexto e inteligência dos terminais
- [ ] Consequências físicas das ações no Linux
- [ ] Interações mais dinâmicas com o terminal (primeiro passo: copiar e colar como no Windows, botão direito, tamanho da letra)
- [ ] Diário, rádio e instruções contextuais
- [ ] Polir completamente a primeira missão (feito: recado ao abrir o terminal, ordem de dificuldade, F1 para dica, aceitar mais respostas; falta o playtest com quem nunca usou terminal)
- [ ] Aceitar diferentes estratégias válidas de resolução
- [ ] Currículo abrangente do básico ao Linux avançado
- [ ] Investigar gargalos de desempenho
- [ ] Reforçar segurança e isolamento dos laboratórios
- [x] Automatizar instalação e distribuição ([ADR 0012](adr/0012-distribuicao-por-release.md))
- [ ] Suporte ao teclado brasileiro ABNT2 (AltGr resolvido; falta testar as teclas mortas de acento no Windows)
- [ ] Suporte a acentos, caracteres especiais e atalhos
- [ ] Localização em português e inglês
- [ ] Padronizar dimensões dos sprites e objetos
- [ ] Expandir assets após consolidar o gameplay

Quem cuida: desempenho e segurança do laboratório, e os assets, ficam com o Lorenzo. Gameplay, missões e feedback seguem no repositório com o Claude.

## Ideias

### Um "cérebro" por terminal

Cada terminal vem com uma engine própria que cuida dos desafios, da lógica, da jogabilidade e da mecânica daquele lugar. Em vez de só conferir arquivos no fim, o cérebro observa o que o jogador faz e reage: dá feedback a cada objetivo, muda o mundo, conversa pelo rádio, abre caminhos. Ainda falta decidir como implementar. Pontos de partida que já existem: o manifesto declarativo da missão (`content/missions`), o validador no labd e a validação automática depois de cada comando (`estacao.gd`). Perguntas abertas:

- O cérebro mora no labd (perto do Linux, vê o estado real) ou na Godot (perto do mundo)? Provavelmente as duas metades: o labd observa e julga, a Godot encena.
- Eventos além de "objetivo cumprido": um processo que nasceu ou morreu, um serviço que subiu, um arquivo apagado por engano.
- Missões com estados intermediários e ramificações, não só uma lista de verificações.

### Consequências físicas

O que acontece no Linux aparece no mundo: apagar o arquivo errado apaga a luz da sala; subir o serviço liga a antena; um processo travado faz a máquina esquentar. A Permission Gate (portão abre, luz verde) é o primeiro exemplo.

### Interações mais dinâmicas

- Hoje o terminal fecha com F10. Procurar jeitos mais naturais de entrar e sair do terminal e de falar com o mundo.
- Evitar idas e vindas cansativas entre NPCs e cenários. Quando existir uma viagem, ela precisa ser divertida.
- Diário, rádio e instruções contextuais dentro do próprio terminal, para o jogador resolver sem sair da tela.
- Uma missão didática que ensine a usar o jogo sem atrito.

### Currículo

Como o Ovelhas Elétricas faz com bancos de dados, ir do básico ao Linux avançado e servidores. Ordem atual da campanha: identidade e redirecionamento → manual → arquivos e pastas → cópia e caminhos → busca e pipes → permissões. Próximos arcos: processos e sinais, serviços e logs, usuários e grupos, pacotes, rede, shell script, agendamento, SSH, servidores web, contêineres, segurança.

### Eventos das missões (primeira versão feita)

Cada missão declara eventos em `apps/godot/scripts/mundo/eventos_missao.gd`: `quando` (objetivo cumprido ou missão concluída) e `acoes`. Ações de estado (`abrir`, `clima`) ficam valendo e são refeitas ao carregar ou reiniciar; ações de momento (`aviso`, `fala`) só acontecem na hora. A Permission Gate deixou de ser um caso especial no código da estação. Próximos tipos: `ligar_equipamento`, `reproduzir_som`, diálogo com outros NPCs. Quando estabilizar, os eventos podem ir para um JSON de dados.

### Living Radio

O rádio da estação usa os sprites existentes e reflete o quarto objetivo de The Silent Radio. A Godot atualiza o indicador e a fala do técnico com a validação assíncrona do labd. As sondas continuam a cada segundo enquanto o mesmo terminal estiver disponível, inclusive escondido com F10 e depois de salvar a conclusão. Falha de leitura, reinício ou encerramento da sessão deixam o equipamento no estado desconhecido. O save registra a conquista da campanha separadamente do sinal atual.

### Narrativa contínua

As missões viram uma história só, não capítulos de curso. Já feito: Before the Storm termina com a nevasca começando e o rádio caindo, que é o começo da The Silent Radio; o rádio volta e a tempestade passa; a Permission Gate abre o servidor. Ideias: rádio com som quando restaurado, NPCs que reagem aos problemas, computadores com funções diferentes, janela da estação mostrando o tempo.

## Revisão técnica (9/12/2026)

- [x] Validação assíncrona: o terminal não trava mais enquanto o labd confere.
- [x] Códigos de falha operacional (125 do podman, 126/127 do exec, morte por sinal) não contam mais como "acesso negado" numa verificação que espera falha.
- [ ] Agrupar verificações por identidade num só `podman exec`, preservando as garantias do validador (Before the Storm tem nove verificações).
- [ ] Medir o volume da grade serializada entre o labd e a Godot e mandar só as linhas que mudaram, se pesar.
- [ ] As verificações não são um retrato atômico do laboratório: o estado pode mudar no meio. Mitigação atual: pedidos durante uma validação geram outra conferência depois dela.
- [ ] Reiniciar espera a validação em andamento terminar (para não misturar estados). Avaliar cancelar em vez de esperar.
- [ ] Atualizar o modelo de ameaças com o que o M5 trouxe (manifestos, validador, verificações como outras identidades).

## Instalação e distribuição

Pergunta: dá para abrir o jogo com poucos cliques ou um só comando? Sim. O que pesa hoje é o ambiente de desenvolvimento; o jogador não precisa dele.

| Dependência | Para desenvolver | Para o jogador |
| --- | --- | --- |
| Godot Editor | Sim | Não: o jogo vai exportado como executável |
| GCC, CMake, Zig | Sim | Não: o labd vai compilado |
| Python, Lizard | Ferramentas e testes | Não |
| libghostty-vt | Compilada localmente | Vai dentro do labd |
| labd | Compilado localmente | Vai junto com o jogo |
| Imagem Debian 13 | Construída localmente | Pré-construída e baixada (ou embutida em tarball) |
| Podman | Sim | Sim, na arquitetura atual |
| WSL 2 (Windows) | Sim | Sim, enquanto o labd rodar no WSL ([ADR 0011](adr/0011-labd-no-wsl.md)) |

Feito no 0.2.0 ([ADR 0012](adr/0012-distribuicao-por-release.md)): release no GitHub com o jogo exportado, o labd portátil e a imagem em tarball; `instalar.sh` no Linux e `Instalar-Terminal-Heroes.cmd` no Windows instalam e atualizam baixando só o que mudou. Falta testar o instalador num Windows de verdade e com alguém que nunca instalou nada.

Caminho proposto (original):

1. Pacote por plataforma: jogo exportado + labd compilado + imagem do laboratório em tarball (`podman load`) ou publicada num registry.
2. Linux: um script ou AppImage que confere o Podman e carrega a imagem na primeira execução.
3. Windows: um instalador que habilita o WSL 2 se preciso, instala o Podman na distro do jogo, copia o labd e carrega a imagem. Depois disso, um atalho abre o jogo.
4. No M6 (QEMU com WHPX no Windows) o Podman e o WSL podem deixar de ser necessários.
