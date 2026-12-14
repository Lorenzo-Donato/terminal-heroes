# Plano mestre — Operation: The Intelligent Penguin

Direção definida pelo Lorenzo em 9/12/2026 para a evolução estrutural do Terminal Heroes: consolidar a Terminal Brain Engine com segurança, jogabilidade, pedagogia, manutenção, escalabilidade e distribuição. O roadmap formal continua em [roadmap.md](roadmap.md) e as ideias soltas em [backlog-gameplay.md](backlog-gameplay.md). A ordem das próximas entregas está no [roadmap](roadmap.md#próximas-etapas).

> O jogador não simula utilizar Linux; ele utiliza Linux de verdade para interagir com um mundo fictício.
>
> O jogador pode quebrar o Linux fictício, mas nunca deve conseguir comprometer o computador real. E quebrar o Linux fictício pode, inclusive, tornar-se uma mecânica educacional.

## Autoridade dos pinguins

A segurança não vem de proibir comandos: uma lista negra de comandos Bash é uma fronteira inadequada, porque há inúmeros jeitos de chegar ao mesmo efeito. Ela vem das fronteiras de execução (contêiner rootless sem rede, raiz só leitura, limites de recursos, capacidades reduzidas, `no-new-privileges`) e de perfis de autoridade por laboratório e missão. Os níveis são narrativos e nunca dão privilégio sobre a máquina real.

| Nível | Papel | O que o jogador pode |
| --- | --- | --- |
| 0 | Recruta | Usuário comum: arquivos próprios, comandos básicos, manuais, navegação. Sistema-base protegido. |
| 1 | Técnico | Equipamentos, permissões, grupos, processos próprios, configurações específicas. |
| 2 | Operador | Ações administrativas delimitadas, automação, serviços, manutenção. |
| 3 | Administrador | Privilégios elevados em laboratórios apropriados e descartáveis. |
| 4 | Engenheiro de sistemas | Kernel, virtualização, redes, recuperação e segurança, de preferência em máquinas virtuais isoladas. |

O `no-new-privileges` impede a elevação por setuid que o `sudo` usa. Por isso não basta instalar o `sudo` na imagem atual: ele será ensinado em laboratórios feitos para isso, provavelmente com QEMU (M6).

## Ciclos

Cada ciclo termina numa versão jogável, com testes, documentação e o que ficou de fora registrado.

### Ciclo A — Antarctic Shield (segurança crítica)

- [x] Auditoria do isolamento em execução: rootless, namespaces, capacidades, seccomp, `no-new-privileges`, nenhum acesso ao host (`integracao_seguranca`)
- [x] Limites reais de processos, threads, CPU, memória, swap, armazenamento, inodes e descritores, testados com cargas finitas (inodes pelo cgroup de memória: o Podman 4.9 não aceita `nr_inodes`)
- [x] Limite agregado de laboratórios, sessões, buffers, históricos e filas (um laboratório por missão, 4 sessões, mensagens de 64 KiB, histórico fixo, fila de escrita de 64 KiB por terminal, uma validação por missão)
- [ ] Filesystem base, ferramentas de validação, imagens e metadados protegidos
- [x] Injeção de argumentos, path traversal, links simbólicos, payloads malformados, sequências de escape (validador não segue links do jogador; payloads hostis no protocolo)
- [x] Supervisão e recuperação independentes do shell: encerrar, restaurar ou recriar um laboratório travado sem reiniciar o jogo
- [x] Limpeza de processos e laboratórios órfãos (ao abrir o jogo e a cada instalação)
- [x] Modelo de ameaças atualizado ([seguranca.md](seguranca.md)) e testes de segurança (`integracao_seguranca`, `integracao_podman`, `testar_isolamento_saves.py`, `payloadsHostis` e testes adversariais por missão)

### Ciclo B — The Penguin Brain (Terminal Brain Engine)

- [x] Um PenguinBrain por estação compartilha o estudo da missão entre PCs e parceiros. F1 na conversa consulta a mesma sequência de pistas do CRT. Esc retorna à escolha.
- [x] O labd valida a missão no PTY existente. A confirmação de uma consulta pode se repetir, mas o Teatro só recebe mudanças de objetivos ou sondas. A Vigília consulta a cada quatro segundos e descarta a leitura após doze segundos sem confirmação.

- [x] Identidade, contexto e estado por terminal. A Revisão em Dupla usa dois PTYs no mesmo laboratório.
- [x] Eventos tipados e regras de missão com gatilhos e argumentos validados
- [x] Catálogo de ações da estação para o portão, clima, rádio e diálogo
- [x] Estados de objetivo por bancada. As regras de conclusão de objetivo exigem a transição confirmada de pendente para cumprido.
- [x] Validações ordenadas por conexão e vinculadas à missão e ao PTY. A estação recusa resultados inconsistentes e as ações do catálogo não disparam novas regras.
- [x] Manifestos com versão de formato e validação no schema e no labd
- [x] Testes determinísticos sem Podman para eventos, projeção do progresso e observação do rádio
- O labd devolve observações do Linux. A Godot publica eventos do jogo e resolve suas ações em `EventosMissao`.

### Ciclo C — A Living Station

Primeira demonstração em [The Silent Radio](a-living-station.md), com diagnóstico, leitura contínua, recuperação, recaída e explicação pós-missão.

- [x] Simular esbarrões, falhas de leitura e interrupções de diálogos em processos Godot isolados. Ver [execução e limites](teatro.md#ensaios-de-caos).
- [x] Ligar o estado do rádio e a memória da oficina a um plantão opcional.
- [ ] Who Am I? como experiência de referência na engine nova
- [ ] Portas, máquinas, luzes, alarmes e equipamentos reutilizáveis, com estados operacional, degradado, indisponível e recuperável
- [ ] Recuperação como mecânica: apagar uma configuração quebra o equipamento, e o jogador investiga e restaura
- [ ] Rádio, diário, briefing e comunicação contextual sem idas e vindas
- [ ] As seis missões numa narrativa contínua
- [ ] Explicação depois de cada missão: o problema, a ferramenta e por que a solução funciona

### Ciclo D — Smooth Penguin

- [x] Desempenho (fase inicial): verificações em lote por conta (`validacao_em_lote`, incluindo `root`), grade incremental no protocolo `labd` ↔ Godot (`alteradas`: 1.988 B → 109 B por linha alterada) e redesenho incremental por linha na Godot (`perfil_terminal.gd`)
- [ ] ABNT2, AltGr, acentos, teclas mortas e Unicode; atalhos sem conflito com programas interativos
- [ ] Português e inglês
- [x] Tela inicial, jogos salvos e configurações (0.2.0)
- [x] Instalador que se atualiza e executável do jogo (0.2.0)
- [x] Diagnóstico de primeira execução (`DiagnosticoAmbiente` em Configurações, executando `labd --diagnostico` sem shell no Linux e no WSL)
- [ ] CI/CD, dependências, análise de vulnerabilidades e releases

### Ciclo E — Beyond the Terminal (preparar, não implementar tudo)

Missões com vários terminais, scripts Bash que automatizam máquinas, estações de desenvolvimento, desafios procedurais, modo livre e conquistas, chefões técnicos, laboratórios QEMU com redes e vários nós. Currículo: shell, arquivos, permissões, processos, Bash, serviços, systemd, armazenamento, redes, SSH, servidores, segurança, backups, contêineres, virtualização e kernel.

## Regras

- Nunca rodar código do jogador no host; nunca rodar cargas destrutivas ilimitadas nos testes.
- Não remover `no-new-privileges` para ter `sudo`.
- Não transformar `estacao.gd` numa coleção de condições por missão; não criar um contêiner por cérebro.
- Nenhuma dependência obrigatória de IA. Soluções simples, robustas e evolutivas.
- Nunca declarar segurança absoluta.

**Security by design. Gameplay first. Every command is an adventure.**
