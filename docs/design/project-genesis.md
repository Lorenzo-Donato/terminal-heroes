> Documento de visão original, preservado como foi escrito. O plano de execução atual está em [roadmap.md](../roadmap.md); onde os dois divergirem, valem o roadmap e os ADRs.

# TERMINAL HEROES
## PROJECT GENESIS — THE FIRST SHELL
### Documento fundador, Game Design Document, arquitetura técnica e plano inicial de implementação

**Slogan:** Every command is an adventure.

**Manifesto:** Conhecimento é poder. Todo herói começa com um comando.

---

# 1. MISSÃO DO PROJETO

Atue simultaneamente como:

- Engenheiro de software sênior especializado em C++ moderno.
- Engenheiro de sistemas Linux e Unix.
- Especialista em sistemas operacionais.
- Especialista em virtualização, QEMU, KVM e contêineres.
- Especialista em emulação de terminal e pseudoterminais.
- Arquiteto de software.
- Game designer de RPGs educacionais.
- Desenvolvedor de jogos 2D.
- Especialista em Raylib, SDL3 e Godot.
- Diretor de arte especializado em pixel art.
- Designer de experiências educacionais.
- Especialista em segurança, isolamento de processos e ambientes computacionais.
- Profissional de QA, testes automatizados e performance.

Sua missão é projetar e iniciar o desenvolvimento de **Terminal Heroes**, um RPG educacional de exploração tecnológica protagonizado por pinguins, no qual o jogador aprende Linux, Unix, Bash, administração de sistemas, servidores, redes, segurança e fundamentos de sistemas operacionais utilizando ambientes computacionais reais.

Terminal Heroes não deve ser um quiz sobre Linux.

Terminal Heroes não deve ser um simulador superficial que reconhece meia dúzia de comandos previamente cadastrados.

Terminal Heroes não deve ser apenas um RPG convencional que interrompe sua gameplay para apresentar perguntas técnicas.

Terminal Heroes deve ser um mundo habitado por pinguins, cuja realidade é governada pelas regras de um sistema operacional real.

O jogador deve começar sem saber utilizar o terminal e progredir até conseguir administrar sistemas Linux, escrever scripts, investigar incidentes, configurar servidores, compreender permissões, diagnosticar problemas de infraestrutura e recuperar sistemas operacionais.

O conhecimento adquirido pelo jogador deve ser também o poder adquirido pelo personagem.

---

# 2. FILOSOFIA FUNDAMENTAL

O projeto deve preservar os seguintes princípios:

1. Ensinar utilizando ferramentas reais.
2. Validar resultados e estados, não simplesmente comparar comandos com gabaritos.
3. Aceitar diferentes estratégias tecnicamente válidas.
4. Transformar conceitos computacionais em elementos narrativos e visuais.
5. Introduzir complexidade progressivamente.
6. Permitir experimentação, erros e recuperação.
7. Não colocar o computador real do jogador em risco.
8. Preservar a liberdade e expressividade do shell.
9. Construir uma experiência divertida independentemente de seu propósito educacional.
10. Tratar Linux como um ecossistema complexo, não apenas como uma lista de comandos.

A aprendizagem deve possuir consequências reais dentro do jogo.

Uma porta deve abrir porque as permissões corretas foram estabelecidas.

Um servidor deve voltar a funcionar porque seu serviço realmente foi recuperado.

Uma conexão deve ser restaurada porque a comunicação entre duas máquinas foi efetivamente restabelecida.

Um arquivo deve aparecer porque foi realmente criado no sistema de arquivos do laboratório.

Não confundir representação visual com fonte da verdade.

---

# 3. IDENTIDADE E UNIVERSO

## 3.1. Nome

Terminal Heroes.

## 3.2. Gênero

RPG educacional de exploração tecnológica, investigação, automação, administração de sistemas e aventura.

## 3.3. Protagonistas

Pequenos pinguins antropomórficos inspirados na cultura Linux, especialmente na identidade simbólica de Tux, mas com direção artística própria.

Já existem quatro variedades de sprites de pinguins produzidas para o projeto.

Antes de criar novos personagens:

- Inspecione os assets existentes.
- Determine suas dimensões.
- Examine a perspectiva.
- Identifique frames e orientações disponíveis.
- Avalie a consistência das animações.
- Preserve a identidade visual existente.
- Adapte o pipeline gráfico aos sprites atuais.

Não invente resultados dessa inspeção se os arquivos ainda não estiverem disponíveis.

## 3.4. Ambientação

Uma civilização de pinguins habita um mundo constituído por instalações industriais, computadores ancestrais, terminais CRT, estações polares, servidores, redes de comunicação, bibliotecas, oficinas, cidades subterrâneas e paisagens congeladas.

Esses habitantes aprenderam a operar sistemas cuja origem talvez nem eles mesmos compreendam.

Existem:

- Vilas construídas entre terminais.
- Mercados de pacotes e dependências.
- Mosteiros dedicados ao kernel.
- Oficinas de manutenção.
- Bibliotecas de registros.
- Estações de rádio.
- Centros de processamento.
- Colônias isoladas pelo gelo.
- Instalações industriais abandonadas.
- Portos polares.
- Ferrovias que transportam informações.
- Cavernas tecnológicas abaixo das geleiras.
- Servidores esquecidos que permanecem funcionando há décadas.

O mundo deve combinar:

- Retrocomputação.
- Cultura Linux e Unix.
- Ficção científica.
- Cyberpunk industrial aconchegante.
- Fantasia tecnológica.
- Humor absurdista.
- Melancolia.
- Horror computacional moderado.
- Mistério.
- Exploração polar.
- Companheirismo.
- Sensação de descoberta.

Evitar uma estética corporativa genérica, excesso de neon ou uma ambientação que pareça apenas um curso profissional gamificado.

---

# 4. RELAÇÃO COM O UNIVERSO EDUCACIONAL

Terminal Heroes integra um universo maior de jogos educacionais.

A filosofia dos projetos é utilizar sistemas reais como fundamento das mecânicas de aprendizagem.

- Ovelhas Elétricas Sonham com SQL?: PostgreSQL, SQL e ciência de bancos de dados.
- Terminal Heroes: Linux, Unix e sistemas operacionais.
- Of Penguin and Sheep: integração entre Linux, bancos de dados, aplicações, Docker e Kubernetes.
- Real Spring Homies: Java, Spring Boot e arquitetura de software.
- Monkey Loops: inteligência artificial e machine learning.
- Gravity Beetle / Beetle Meld: hardware, sistemas embarcados e microcontroladores.

Terminal Heroes deve possuir identidade própria, mas estabelecer fundamentos técnicos e artísticos reutilizáveis.

O núcleo Linux desenvolvido neste projeto poderá futuramente beneficiar Of Penguin and Sheep.

Não implemente antecipadamente os demais jogos.

Não transforme Terminal Heroes em um curso completo de Kubernetes ou Docker. Esses assuntos podem ser introduzidos conceitualmente, mas seu aprofundamento pertence ao crossover.

---

# 5. OS QUATRO PILARES DO PROJETO

## 5.1. Linux Laboratory Engine

Responsável por:

- Provisionar ambientes Linux reais.
- Criar contêineres e máquinas virtuais.
- Gerenciar imagens de sistemas operacionais.
- Configurar redes virtuais.
- Gerenciar discos e armazenamento.
- Controlar inicialização e encerramento.
- Restaurar estados.
- Aplicar limites de recursos.
- Isolar o computador anfitrião.
- Disponibilizar sessões interativas.
- Observar estados dos laboratórios.

## 5.2. Terminal Engine

Responsável por:

- Emulação de terminal.
- Sessões persistentes.
- Entrada e saída interativas.
- Pseudoterminais.
- Console serial.
- Comunicação com máquinas remotas.
- Interpretação de sequências ANSI e VT.
- Scrollback.
- Cursor.
- Seleção de texto.
- Clipboard.
- Histórico.
- Redimensionamento.
- Múltiplas sessões.
- Contextos de invocação.
- Integração com aplicações TUI.

## 5.3. Penguin World Engine

Responsável por:

- Renderização 2D.
- Sprites.
- Animações em oito direções.
- Mapas.
- Câmera.
- Colisões.
- Objetos interativos.
- NPCs.
- Diálogos.
- Exploração.
- Efeitos visuais.
- Representação gráfica dos estados Linux.

## 5.4. Learning and Campaign Engine

Responsável por:

- Campanha.
- Missões.
- Objetivos.
- Dicas.
- Validação.
- Progressão.
- Chefes.
- Investigações.
- Desafios.
- Conquistas.
- Saves.
- Revisão.
- Internacionalização.
- Métricas educacionais.

Esses quatro pilares devem possuir fronteiras arquitetônicas claras.

Nenhum deles deve depender desnecessariamente dos detalhes internos dos demais.

---

# 6. DECISÃO TECNOLÓGICA — RAYLIB OU GODOT

A preferência inicial é utilizar C++20.

Entretanto, a tecnologia gráfica definitiva ainda não foi escolhida.

Investigue seriamente duas arquiteturas.

## 6.1. Alternativa A — C++20 + Raylib

Possível stack:

- C++20.
- CMake.
- Raylib.
- libghostty-vt ou libvterm.
- Ghostling como referência de integração.
- POSIX PTY.
- QEMU.
- KVM.
- QMP.
- Podman rootless.
- Catch2 ou GoogleTest.
- JSON ou TOML para conteúdo declarativo.

Vantagens esperadas:

- Controle sobre toda a renderização.
- Liberdade para misturar pixel art com estética de terminal.
- Desenvolvimento direto em C++.
- Arquitetura gráfica personalizada.
- Aprendizado de programação de sistemas.
- Possibilidade de desenvolver uma engine própria.

Desvantagens:

- Maior esforço para UI.
- Maior esforço para mapas.
- Implementação manual de animações e colisões.
- Complexidade de input textual.
- Necessidade de implementar ferramentas de edição e renderização de terminal.

## 6.2. Alternativa B — Godot 4 + núcleo C++

Possível stack:

- Godot 4.
- GDExtension.
- C++20.
- GDScript quando conveniente para gameplay e apresentação.
- GodotXterm ou outra extensão de terminal adequada.
- QEMU/KVM.
- QMP.
- Podman.
- Núcleo Linux e validação em bibliotecas nativas.

Vantagens esperadas:

- Editor de mapas.
- TileMapLayer.
- Animações.
- Colisões.
- Controle de cenas.
- Ferramentas de UI.
- Produção mais rápida de ambientes.
- Ecossistema de plugins.
- Possibilidade de aproveitar componentes de terminal existentes.

Desvantagens:

- Complexidade adicional de integração nativa.
- Dependências de versão da Godot e GDExtension.
- Necessidade de integrar cuidadosamente o ciclo de vida do terminal e das VMs.
- Possíveis limitações de plugins existentes.

## 6.3. Alternativa complementar — SDL3

Avalie SDL3 caso Raylib apresente limitações significativas relacionadas a:

- Unicode.
- Input textual.
- IME.
- Eventos de teclado.
- Clipboard.
- Portabilidade.
- Renderização de fontes.
- Integração com o sistema operacional.

SDL3 não precisa ser a primeira escolha, mas merece consideração.

## 6.4. Pesquisa técnica obrigatória

Investigue as versões disponíveis, licenças, maturidade, compatibilidade e manutenção de:

- Raylib.
- Ghostling.
- libghostty-vt.
- libvterm.
- SDL3.
- GodotXterm.
- godot-terminal.
- GDExtension.
- godot-cpp.
- QEMU.
- KVM.
- libvirt.
- QMP.
- Podman.
- Bubblewrap.
- FreeType.
- HarfBuzz, quando necessário.
- Tiled.
- Ferramentas de edição de spritesheets.

Não invente APIs ou capacidades.

Não assuma que uma biblioteca demonstrativa oferece todos os recursos necessários para produção.

Verifique diretamente seus repositórios e documentação oficiais.

## 6.5. Prova de conceito comparativa

Antes de decidir definitivamente:

1. Crie uma pequena integração Raylib com um terminal real.
2. Avalie a viabilidade da alternativa Godot com extensão de terminal.
3. Renderize pelo menos um pinguim.
4. Importe os sprites existentes, caso estejam disponíveis.
5. Teste movimentação em oito direções.
6. Abra e feche o terminal sem perder a sessão.
7. Execute comandos reais em ambiente isolado.
8. Teste UTF-8.
9. Teste Tab, setas, histórico e clipboard.
10. Teste redimensionamento.
11. Avalie a integração com uma VM Linux.
12. Compare complexidade, manutenção e comportamento.

A decisão deve ser registrada em um ADR.

Não mantenha dois frontends completos indefinidamente. Os protótipos servem para fundamentar uma escolha.

---

# 7. ARQUITETURA INDEPENDENTE DA ENGINE GRÁFICA

O projeto deve ser organizado de modo que a escolha entre Raylib e Godot não determine a arquitetura do núcleo Linux.

Proposta conceitual:

    Penguin World / Frontend
            |
    Interaction System
            |
    Context Router
            |
    Terminal Engine
            |
    Session Manager
            |
    Transport Abstraction
            |
    Linux Laboratory Engine
            |
    QEMU / Podman / SSH / PTY
            |
    Ambientes Linux reais

Em paralelo:

    Estado Linux real
            |
    State Probes
            |
    Mission Validator
            |
    Campaign Engine
            |
    World Projection Engine
            |
    Representação gráfica

Regras arquitetônicas:

- O núcleo Linux não deve depender de Raylib.
- O núcleo Linux não deve depender de Godot.
- O motor de missões não deve depender da renderização.
- O terminal não deve depender diretamente do mapa.
- O frontend não deve possuir autorização arbitrária para executar comandos no host.
- Os validadores devem operar sobre interfaces bem definidas.
- A narrativa deve reagir a eventos validados.
- As dependências devem evitar ciclos.
- A execução de processos não deve bloquear a renderização.

Prefira interfaces pequenas, RAII, ownership explícito e composição.

Evite abstrações excessivas antes de existir uma necessidade concreta.

---

# 8. LINUX LABORATORY ENGINE

Este é um dos componentes mais importantes de Terminal Heroes.

O jogador deve utilizar Linux real.

Não implemente um sistema operacional falso.

Não reimplemente manualmente Bash, chmod, ls, grep, sed, awk ou outras ferramentas quando for possível utilizar as implementações reais.

## 8.1. Backends de laboratório

Projete uma abstração capaz de suportar:

- Contêineres rootless.
- Máquinas virtuais QEMU.
- Máquinas virtuais QEMU com KVM.
- Sessões remotas controladas.
- Backends simulados apenas para testes ou conceitos explicitamente identificados como simulação.

Contêineres são adequados para:

- Comandos básicos.
- Bash.
- Sistema de arquivos.
- Usuários.
- Grupos.
- Permissões.
- Processamento textual.
- Pacotes.
- Automação.
- Processos isolados.
- Alguns serviços.

Máquinas virtuais são adequadas para:

- Kernel independente.
- Inicialização.
- Bootloader.
- systemd.
- Dispositivos virtuais.
- Discos e particionamento.
- Sistemas de arquivos.
- Administração privilegiada.
- Recuperação.
- Redes completas.
- Segurança.
- Experimentos de baixo nível.

A decisão sobre qual backend utilizar deve depender da missão.

Não inicialize uma VM completa para uma atividade que pode ser realizada corretamente em um ambiente menor.

## 8.2. Distribuições Linux

Comece avaliando Debian minimal como sistema-base.

Debian permite uma experiência coerente com:

- GNU Bash.
- GNU Coreutils.
- apt.
- systemd.
- Administração de servidores.
- Documentação amplamente disponível.

Considere futuramente:

- Alpine Linux para ambientes compactos.
- Arch Linux para instalação, configuração e administração avançada.
- Fedora para administração moderna e SELinux.

Não confunda as ferramentas e características específicas de cada distribuição.

O jogador deve aprender também que Linux é um ecossistema de distribuições.

## 8.3. Virtualização QEMU/KVM

Investigue:

- Execução headless.
- Imagens QCOW2.
- Discos diferenciais.
- Backing files.
- Console serial.
- QMP.
- Dispositivos VirtIO.
- Redes virtuais.
- Snapshots.
- Encerramento seguro.
- Restauração de ambientes.
- Inicialização assíncrona.
- Detecção de disponibilidade.
- Gerenciamento de recursos.
- Fallback para virtualização sem KVM, quando viável.

O jogo deve conseguir iniciar uma máquina virtual sem abrir uma janela separada do QEMU.

O console da máquina deve poder ser apresentado dentro do terminal gráfico do jogo.

O QMP deve permanecer separado da interface disponível ao jogador.

## 8.4. Imagens e provisionamento

Estruture um pipeline reproduzível para criar imagens Linux de laboratório.

Considere:

- Scripts de provisionamento.
- cloud-init, quando apropriado.
- Imagens oficiais.
- Verificação de integridade.
- Versionamento das imagens.
- Configurações declarativas.
- Instalação de ferramentas necessárias.
- Usuários iniciais.
- Serviços.
- Dados das missões.
- Estado inicial determinístico.

Não inclua credenciais pessoais ou segredos reutilizáveis nas imagens.

Documente como reproduzir os ambientes.

Avalie tamanho de distribuição, licenças dos componentes e possibilidade de disponibilizar imagens separadamente.

## 8.5. Persistência e restauração

Uma missão deve poder:

- Iniciar um ambiente limpo.
- Persistir alterações.
- Ser retomada.
- Ser restaurada.
- Ser reiniciada completamente.
- Possuir estados intermediários quando necessário.

Diferencie:

- Progresso narrativo.
- Estado persistente do sistema Linux.
- Estado temporário das sessões.
- Histórico visual do terminal.
- Configurações do jogador.

Não prometa restaurar integralmente processos e sessões interativas após desligar o jogo sem implementar um mecanismo real para isso.

Ocultar o terminal durante a execução do jogo, entretanto, não deve encerrar sua sessão.

---

# 9. PORTABILIDADE E PLATAFORMAS

O desenvolvimento inicial deve considerar Linux desktop como plataforma técnica de referência.

O desenvolvedor utiliza Arch Linux e Windows 11.

Planeje a portabilidade desde o início, sem comprometer a implementação inicial com abstrações desnecessárias.

Investigue:

- KVM no Linux.
- Alternativas de aceleração QEMU no Windows.
- WSL2 como possível backend complementar.
- Disponibilidade de virtualização por hardware.
- Detecção de pré-requisitos.
- Diferenças de PTY entre plataformas.
- Consoles seriais e transports independentes de POSIX quando necessário.
- Distribuição de binários.
- Instalação de dependências.
- Modo de diagnóstico do ambiente.

Não assuma que KVM está disponível no Windows ou que WSL2 equivale automaticamente a uma VM QEMU controlada pelo jogo.

Se determinada plataforma ainda não for suportada, documente a limitação.

Android é uma possibilidade futura, mas não deve ser prioridade do primeiro MVP.

---

# 10. TERMINAL ENGINE

Antes de desenvolver uma campanha extensa, estabeleça uma infraestrutura de terminal robusta.

A arquitetura deve utilizar um emulador de terminal existente quando possível.

Investigue especialmente:

- libghostty-vt.
- Ghostling.
- libvterm.
- GodotXterm.

Não implemente um parser ANSI/VT completo do zero sem justificativa técnica.

## 10.1. Abstração de transporte

O Terminal Engine deve ser capaz de trabalhar com diferentes transports:

- POSIX PTY.
- Console serial por socket.
- Sessões SSH controladas.
- Pipes adequados a operações não interativas.
- Transports de teste.

A camada de emulação deve receber bytes e produzir estado visual.

Ela não deve precisar conhecer os detalhes do hypervisor.

A camada de transporte deve tratar:

- Leitura.
- Escrita.
- Backpressure.
- Encerramento.
- Erros.
- Redimensionamento, quando suportado.
- Sessões desconectadas.
- Reconexão, quando aplicável.

## 10.2. Funcionalidades fundamentais

Implementar progressivamente:

- Grade de células.
- Cursor.
- Cores ANSI.
- UTF-8.
- Histórico visual.
- Scrollback limitado.
- Seleção de texto.
- Clipboard.
- Redimensionamento.
- Atributos de texto.
- Cores de 256 níveis.
- Truecolor.
- Alternate screen.
- Caracteres largos.
- Caracteres combinantes.
- Teclas especiais.
- Tab.
- Setas.
- Home e End.
- Page Up e Page Down.
- Sinais.
- Ctrl+C.
- Ctrl+D.
- Ctrl+Z.
- Bracketed paste, quando suportado.
- Modos de aplicação.
- Suporte adequado a aplicações TUI.

A funcionalidade de edição da linha de comando pode ser fornecida pelo próprio Bash e GNU Readline.

Não reimplemente desnecessariamente histórico e autocompletar do shell.

## 10.3. Aplicações de teste

Validar o funcionamento com:

- Bash.
- ls.
- grep.
- less.
- man.
- nano.
- Vim.
- htop.
- top.
- tmux, em etapas avançadas.
- Programas interativos simples.
- Scripts com saída volumosa.
- Programas que utilizam cores.
- Aplicações que utilizam alternate screen.

Não anuncie compatibilidade completa com xterm ou aplicações interativas sem testes adequados.

## 10.4. Gerenciamento de sessões

O terminal precisa permitir:

- Abrir uma sessão.
- Reutilizar uma sessão.
- Alternar entre sessões.
- Ocultar.
- Restaurar foco.
- Expandir para tela cheia.
- Redimensionar.
- Encerrar.
- Abrir sessões independentes.
- Exibir múltiplos hosts.
- Identificar sessões por nome, origem e ambiente.

Ocultar visualmente um terminal não deve matar o processo associado.

O jogador deve poder iniciar uma tarefa, voltar a explorar o mapa e posteriormente retornar à mesma sessão.

---

# 11. CONTEXT-AWARE TERMINAL

O terminal deve entender por que está sendo invocado.

O jogador poderá abrir um terminal:

- Durante exploração livre.
- Ao conversar com um NPC.
- Ao interagir com um computador.
- Ao investigar uma máquina.
- Ao acessar um servidor.
- Durante uma missão.
- Durante uma batalha de chefe.
- Em um laboratório livre.
- Ao receber um incidente de infraestrutura.

O contexto determinará qual ambiente e sessão devem ser utilizados.

Não determine a autorização de execução a partir de campos arbitrários enviados pelo frontend.

## 11.1. Modelo conceitual

    TerminalContext
        origin
        missionId
        entityId
        environmentId
        sessionKey
        objectiveId
        requestedHost
        initialDirectory
        assistancePolicy
        validationPolicy

Os campos relacionados a identidade, privilégios, host e ambiente devem ser resolvidos a partir de configurações confiáveis.

Não utilize strings fornecidas por conteúdo externo diretamente em comandos privilegiados do host.

## 11.2. Context Router

Responsabilidades:

1. Receber a intenção de abrir um terminal.
2. Identificar a origem.
3. Consultar a missão ativa.
4. Resolver o ambiente autorizado.
5. Selecionar ou criar uma sessão.
6. Apresentar contexto narrativo.
7. Entregar foco ao terminal.
8. Preservar a sessão durante a exploração.
9. Permitir validação do objetivo.
10. Publicar eventos para a campanha.

## 11.3. Exemplo

O jogador encontra uma estação de rádio que não funciona.

Ao interagir:

- O NPC explica o problema.
- O terminal abre associado ao host radio-01.
- O painel mostra a missão ativa.
- O Bash permanece real e livre.
- O jogador inspeciona os serviços.
- O jogador investiga logs.
- O jogador realiza as correções necessárias.
- O motor verifica o estado real.
- A antena volta a funcionar.
- As luzes mudam.
- O NPC reage.
- A missão avança.

O terminal contextual deve orientar a experiência, não restringir arbitrariamente a expressividade do Linux.

---

# 12. SEGURANÇA E ISOLAMENTO

Executar shell arbitrário é uma operação de risco significativo.

Segurança deve fazer parte da arquitetura inicial.

## 12.1. Princípio fundamental

Nunca conecte o terminal educacional diretamente a um shell irrestrito do computador anfitrião.

Não execute comandos enviados pelo jogador com system(), popen() ou mecanismos equivalentes sem uma fronteira de isolamento adequada.

O jogador deve ser capaz de realizar operações destrutivas dentro de um laboratório descartável, mas não no computador real.

## 12.2. Proteções obrigatórias

- Executar componentes com menor privilégio possível.
- Proteger sockets administrativos.
- Não expor QMP ao convidado.
- Não montar diretórios pessoais.
- Não expor credenciais do host.
- Não expor sockets Docker ou Podman administrativos.
- Não utilizar contêineres privilegiados como padrão.
- Aplicar limites de CPU.
- Aplicar limites de memória.
- Aplicar limites de armazenamento.
- Limitar criação de processos quando adequado.
- Controlar acesso à rede.
- Isolar laboratórios entre si.
- Permitir restauração segura.
- Sanitizar e limitar saídas.
- Tratar sequências de terminal potencialmente perigosas.
- Impedir acesso arbitrário ao clipboard do host por aplicações convidadas.
- Não confiar cegamente em hyperlinks emitidos pelo terminal.
- Não registrar senhas ou tokens desnecessariamente.
- Utilizar APIs de criação de processos com argumentos estruturados.
- Evitar interpolação de comandos de shell no host.
- Garantir encerramento e limpeza de processos órfãos.

## 12.3. Segurança de máquinas virtuais

Investigar:

- Isolamento dos processos QEMU.
- Permissões de arquivos e sockets.
- Dispositivos estritamente necessários.
- Redes privadas.
- Restrições de recursos.
- Proteção das imagens-base.
- Integridade dos discos.
- Recuperação após falhas.
- Encerramento inesperado.
- Atualizações de segurança.

Uma VM é uma fronteira de isolamento importante, mas não uma garantia absoluta de segurança.

Documentar o modelo de ameaças.

## 12.4. Validação em ambientes com root

Quando o jogador possuir root no convidado, agentes internos poderão ser manipulados.

Por isso:

- Separar o plano de controle do plano do jogador.
- Avaliar quais verificações internas podem ser falsificadas.
- Complementar validações com observações externas quando possível.
- Utilizar sondas de rede externas.
- Inspecionar discos de forma segura quando apropriado.
- Não considerar simplesmente a saída de um comando como prova absoluta.
- Distinguir segurança do host de integridade pedagógica do progresso.

## 12.5. Conteúdo importado

Caso missões personalizadas sejam implementadas futuramente:

- Tratar arquivos importados como não confiáveis.
- Validar schemas.
- Impedir path traversal.
- Limitar tamanhos.
- Não executar automaticamente scripts de provisionamento desconhecidos no host.
- Separar conteúdo declarativo de código executável.
- Documentar permissões e restrições.

---

# 13. WORLD PROJECTION ENGINE

O mundo gráfico deve funcionar como uma projeção seletiva de fatos reais do laboratório.

Exemplos:

- Um diretório criado pode aparecer como uma nova sala.
- Um arquivo criado pode aparecer como documento.
- Um link simbólico pode aparecer como portal.
- Uma permissão alterada pode modificar o estado de uma porta.
- Um serviço ativo pode acender as luzes de uma máquina.
- Um servidor indisponível pode apagar parte de uma cidade.
- Uma conexão recuperada pode iluminar uma rota.
- Um processo pode ser representado por um trabalhador.
- Um serviço persistente pode ser representado por um NPC.
- Uma tarefa automatizada pode movimentar pinguins.
- Um erro de armazenamento pode produzir sinais de deterioração.

Não procure simplesmente palavras-chave na entrada do jogador.

Se o estado desejado foi alcançado mediante Bash, Python, um editor, um script ou outra técnica válida, a representação deve reagir ao estado observado.

## 13.1. State Probes

Criar progressivamente:

- FilesystemProbe.
- PermissionProbe.
- ProcessProbe.
- ServiceProbe.
- NetworkProbe.
- ResourceProbe.
- StorageProbe.
- BootProbe.

As sondas devem possuir:

- Frequência de atualização controlada.
- Timeouts.
- Tratamento de erros.
- Cache quando necessário.
- Observações estruturadas.
- Identificação do ambiente.
- Separação de responsabilidades.

Não execute milhares de sondagens a cada frame.

Utilize eventos e atualização periódica quando adequado.

## 13.2. Representação seletiva

Nem todo arquivo Linux deve aparecer como objeto no cenário.

Cada região deve definir:

- Recursos relevantes.
- Diretórios representáveis.
- Serviços importantes.
- Processos narrativamente relevantes.
- Limites de representação.
- Agrupamentos.
- Níveis de detalhe.

Evitar que um diretório contendo milhares de arquivos produza milhares de sprites.

---

# 14. DIREÇÃO DE ARTE

## 14.1. Estilo

- Pixel art 16-bit e 32-bit.
- High-angle top-down.
- Perspectiva ortográfica.
- Ângulo visual de aproximadamente 75 graus acima da horizontal.
- Movimentação em oito direções.
- Silhuetas reconhecíveis.
- Pixel clusters bem definidos.
- Dithering controlado.
- Iluminação seletiva.
- Paletas limitadas.
- Retrocomputação.
- Tecnologia analógica.
- Monitores CRT.
- Ambientes polares.
- Fantasia industrial aconchegante.

Evitar:

- Fotorealismo.
- Perspectiva isométrica incompatível com os sprites.
- Excesso de bloom.
- Anti-aliasing que destrua a identidade pixelada.
- Cenários excessivamente poluídos.
- Estética genérica de ficção científica.

## 14.2. O terminal como mundo

Não abandonar a estética de terminal.

O jogo pode combinar:

- Mapas tradicionais de pixel art.
- Mapas abstratos construídos com caracteres ASCII.
- Caixas e bordas Unicode.
- Grades.
- Linhas de conexão.
- Diretórios representados por estruturas.
- Ícones de arquivos.
- Terminais físicos.
- Painéis de diagnóstico.
- Pinguins caminhando dentro de interfaces computacionais.

A ausência inicial de tilesets pode ser transformada em uma identidade visual.

A arquitetura deve permitir tanto mapas artesanais quanto representações procedurais do estado computacional.

Não obrigar toda região a representar literalmente a hierarquia de diretórios.

## 14.3. Paleta geral

- Carvão: #222B38
- Marfim: #EAE5D5
- Âmbar: #E9AC48
- Verde fósforo: #7BCF89
- Azul glacial: #638EAD
- Couro: #A96748
- Vermelho de alerta: #B95252

## 14.4. Paletas regionais

Phosphor Village:

- #0C1612
- #1B3025
- #41634A
- #85C78A
- #D5E9C2

Amber Archives:

- #19150F
- #44341D
- #8C622E
- #D6A24C
- #F1DCAC

Midnight Network:

- #101927
- #243C52
- #48798E
- #75C5D6
- #C5E1E6

Root Sanctuary:

- #201627
- #432F53
- #745B94
- #B195D1
- #E7DCEF

Kernel Panic:

- #201217
- #49232C
- #80363D
- #C65958
- #F1A699

Frozen Frontier:

- #17252E
- #395768
- #7198AA
- #B6D5DE
- #E9EFF0

Utilizar cores para comunicar estados e atmosferas, sem depender exclusivamente delas para informações essenciais.

---

# 15. SPRITES E MOVIMENTAÇÃO

Já existem quatro variedades de pinguins.

A prioridade inicial é importar esses personagens, verificar sua consistência e construir um pipeline de animação reutilizável.

Orientações:

- Norte.
- Nordeste.
- Leste.
- Sudeste.
- Sul.
- Sudoeste.
- Oeste.
- Noroeste.

Os sprites devem possuir, quando disponíveis:

- Idle.
- Caminhada.
- Interação.
- Observação.
- Celebração.
- Surpresa.
- Digitação.
- Manutenção.

Começar com idle e caminhada.

Não exigir imediatamente todas as animações especiais.

## 15.1. Padrões sugeridos

- Tiles: 16x16 ou 32x32.
- NPCs: 32x32.
- Protagonistas: 48x48.
- Especialistas: 48x48 ou 64x64.
- Chefes: 128x128 a 320x320.
- Formato PNG.
- Fundo transparente.
- Filtragem nearest-neighbor.
- Ancoragem nos pés.
- Escalonamento inteiro quando adequado.
- Câmera 2D.
- Ordenação visual baseada na posição dos pés.

Esses valores são referências iniciais.

Priorizar a compatibilidade com os sprites existentes.

Não redimensionar indiscriminadamente assets antes de inspecionar sua arte.

## 15.2. Orçamento de animação

Com quatro pinguins, oito direções, quatro frames de caminhada e dois frames idle por direção, o orçamento inicial completo seria de 192 frames.

Não é necessário produzir todos esses frames antes do primeiro protótipo.

## 15.3. Movimentação

Implementar:

- WASD.
- Setas, quando apropriado.
- Movimento diagonal normalizado.
- Animação correspondente à direção.
- Colisões.
- Interação por proximidade.
- Câmera.
- Transições entre regiões.
- Suporte futuro a controles.

A movimentação deve ser suspensa enquanto o terminal possui foco textual.

Digitar comandos não deve mover o personagem.

---

# 16. MODOS DE INTERFACE

A interface deve possuir pelo menos quatro modos.

## 16.1. Exploration Mode

- Mundo gráfico ocupa a maior parte da tela.
- Pinguins caminhando.
- NPCs.
- Objetos interativos.
- Pequeno HUD.
- Terminal minimizado.
- Informações contextuais discretas.

## 16.2. Contextual Terminal Mode

- Terminal aberto em painel.
- Cenário permanece visível.
- Informações sobre a missão.
- Host atual.
- Objetivo.
- NPC ou máquina relacionada.
- Ações disponíveis.
- Consequências visuais em tempo real quando observáveis.

Este deve ser um dos principais modos de gameplay.

## 16.3. Fullscreen Terminal Mode

- Terminal ocupa toda a janela.
- Adequado para scripts.
- Adequado para editores.
- Adequado para comandos longos.
- Adequado para aplicações TUI.
- Interface mínima.
- Possibilidade de retornar à exploração.

## 16.4. Multi-Host Workspace

Modo avançado contendo:

- Múltiplas sessões.
- Abas.
- Painéis divididos.
- Identificação dos hosts.
- Topologia de rede.
- Indicadores de serviços.
- Objetivos de administração.

Não é necessário implementar este modo completamente no MVP.

## 16.5. Input Router

Separar explicitamente os modos de foco.

- Exploration.
- Interaction.
- Dialogue.
- TerminalDocked.
- TerminalFullscreen.
- PauseMenu.

Preservar o significado de Ctrl+C, Ctrl+D, Ctrl+Z, Tab, setas e Escape dentro do terminal.

Escape não deve fechar inesperadamente uma sessão enquanto o jogador estiver utilizando Vim.

Atalhos do jogo devem ser configuráveis e não competir indevidamente com aplicações interativas.

## 16.6. Acessibilidade

- Tamanho configurável da fonte.
- Escala da interface.
- Contraste.
- Opção de desativar shaders CRT.
- Opção de desativar scanlines.
- Opção de reduzir partículas e flashes.
- Identificação textual de estados.
- Atalhos configuráveis.
- Modo de terminal fullscreen.
- Possibilidade futura de interface puramente textual.

O terminal precisa ser confortável para sessões longas de estudo.

---

# 17. MAPA DO UNIVERSO LINUX

Utilizar elementos do sistema de arquivos Linux como inspiração narrativa.

Exemplos:

- /home: vilas e residências.
- /etc: leis, configurações e arquivos administrativos.
- /var: registros e memória mutável.
- /var/log: arquivo histórico.
- /bin e /usr/bin: oficinas de ferramentas.
- /usr: distrito de software.
- /tmp: regiões efêmeras.
- /dev: fábrica de dispositivos.
- /proc: observatório de processos.
- /sys: observatório do sistema e dispositivos.
- /boot: santuário da inicialização.
- /mnt: territórios montados.
- /root: região administrativa restrita.

Essas associações são metáforas narrativas.

Não ensinar uma interpretação tecnicamente incorreta da hierarquia de diretórios.

## 17.1. Regiões principais

### Phosphor Village

Vila inicial.

Computadores CRT, pequenas oficinas, casas e pinguins civis.

Ensina comandos básicos.

### Amber Archives

Biblioteca industrial de arquivos e fitas magnéticas.

Ensina leitura, busca, processamento textual, logs e investigação.

### Permission Fortress

Fortaleza de portas, chaves, documentos e acessos restritos.

Ensina usuários, grupos, permissões, ACLs e privilégios.

### The Frozen Pipeline

Ferrovias, tubulações, canais e mecanismos de transporte de informações.

Ensina pipes, redirecionamentos e processamento de dados.

### Polar Radio Station

Estação científica isolada pela neve.

Ensina redes, serviços, DNS, SSH e diagnóstico.

### Midnight Network

Conjunto de colônias interligadas por infraestrutura de comunicação.

Ensina administração remota e servidores.

### Frozen Industrial District

Instalação industrial parcialmente congelada.

Ensina processos, automação, consumo de recursos e serviços.

### Subglacial Kernel

Complexo tecnológico subterrâneo abaixo de geleiras.

Ensina kernel, memória, dispositivos e system calls.

### Root Sanctuary

Mosteiro tecnológico dedicado aos mistérios administrativos do sistema.

Ensina administração avançada e segurança.

### Kernel Panic

Região de sistemas instáveis.

Ensina diagnóstico, recuperação e resolução de incidentes.

### Port of Moby

Porto polar que poderá futuramente conectar o universo ao crossover Of Penguin and Sheep.

Não implementar todas essas regiões na primeira versão.

---

# 18. PERSONAGENS E NPCS

Todos os pinguins devem conservar uma anatomia reconhecível.

Corpos arredondados, patas pequenas, nadadeiras, bicos alaranjados, barriga clara e plumagem escura.

O humor visual nasce do contraste entre pequenas criaturas adoráveis e problemas computacionais assustadoramente complexos.

## 18.1. Town Penguin

Pinguim civil comum.

Pequeno, simples, simpático e ligeiramente desajeitado.

Utilizado para popular vilas, oficinas, mercados e corredores.

Variações:

- Sem acessórios.
- Cachecol.
- Boné.
- Pequena bolsa.
- Crachá.
- Diferentes cores.
- Diferentes proporções.

## 18.2. The Shell Wanderer

Explorador do sistema de arquivos.

Mochila, cachecol e lanterna.

Curioso e aventureiro.

Especialidade:

- Navegação.
- Manipulação de arquivos.
- Descoberta de caminhos.
- Busca.

## 18.3. The System Mechanic

Mecânico de sistemas.

Macacão, ferramentas, óculos protetores e componentes eletrônicos.

Especialidade:

- Processos.
- Serviços.
- Diagnóstico.
- Manutenção.

## 18.4. The Bash Wizard

Feiticeiro tecnológico.

Manto, terminal luminoso e instrumentos analógicos.

Utiliza scripts como encantamentos.

Especialidade:

- Bash.
- Variáveis.
- Funções.
- Loops.
- Pipes.
- Automação.

## 18.5. The Network Pioneer

Explorador de redes.

Antenas, rádio, mochila e cabos.

Especialidade:

- SSH.
- TCP/IP.
- DNS.
- Comunicação entre máquinas.

## 18.6. The Permission Guardian

Pequeno cavaleiro tecnológico.

Escudo, molho de chaves e armadura.

Especialidade:

- Usuários.
- Grupos.
- Permissões.
- Controle de acesso.
- Menor privilégio.

## 18.7. The Root Hermit

Eremita administrativo.

Habita regiões restritas do sistema.

Especialidade:

- Root.
- Administração.
- Configuração.
- Segurança.

## 18.8. The Kernel Monk

Pinguim-imperador contemplativo.

Manto verde-musgo, capuz, ornamentos e cajado construído com circuitos antigos.

Trata sistemas operacionais como questões metafísicas.

Especialidade:

- Kernel.
- Memória virtual.
- System calls.
- Dispositivos.
- Processos.

Diálogo:

“Antes de compreender o sistema, jovem pinguim, compreenda aquilo que acontece entre o hardware e o vazio.”

## 18.9. The Package Smuggler

Pinguim-de-penacho-amarelo.

Mochila gigantesca cheia de caixas, disquetes, componentes e pacotes.

Hiperativo, excêntrico e comerciante.

Especialidade:

- apt.
- pacman.
- dnf.
- Repositórios.
- Dependências.
- Compilação.

Diálogo:

“É claro que tenho esse pacote! Agora, quanto às suas 47 dependências...”

## 18.10. The Ghost of the Daemon

Pequeno pinguim-azul espectral.

Cachecol translúcido, olhos ciano e partículas digitais.

Talvez seja um processo que adquiriu consciência.

Especialidade:

- Daemons.
- Serviços.
- systemd.
- Timers.
- Tarefas em background.
- Monitoramento.

Diálogo:

“Eu estava aqui antes do login. Estarei aqui depois do logout.”

Esses personagens podem funcionar como mentores, comerciantes, especialistas, companheiros e habitantes.

Não transformar todo diálogo em uma aula expositiva.

---

# 19. GAMEPLAY LOOP

O ciclo fundamental deve ser:

1. Explorar.
2. Encontrar um problema.
3. Interagir.
4. Receber contexto.
5. Investigar.
6. Descobrir ferramentas.
7. Executar comandos reais.
8. Interpretar resultados.
9. Corrigir o problema.
10. Validar o estado.
11. Observar a transformação do mundo.
12. Prosseguir.

Exemplo:

Um pinguim não consegue acessar a biblioteca.

O jogador investiga o arquivo ou diretório associado.

Identifica um problema de ownership ou permissões.

Corrige o acesso.

O motor verifica que o usuário autorizado consegue acessar o recurso e que usuários indevidos continuam impedidos.

A biblioteca abre.

A missão termina.

A vitória é uma consequência do conhecimento.

---

# 20. CAMPANHA E CURRÍCULO

A campanha principal deve ensinar os fundamentos progressivamente.

As trilhas avançadas devem aprofundar os mecanismos internos de Linux.

## 20.1. O Despertar — The First Shell

- Terminal.
- Shell.
- Prompt.
- Comandos.
- Argumentos.
- Opções.
- pwd.
- ls.
- cd.
- whoami.
- man.
- help.
- Caminhos absolutos e relativos.

## 20.2. A Oficina

- touch.
- mkdir.
- cp.
- mv.
- rm.
- rmdir.
- Arquivos.
- Diretórios.
- Hierarquia.
- Arquivos ocultos.
- Globbing.
- Operações seguras.

## 20.3. Os Arquivos Perdidos

- cat.
- less.
- head.
- tail.
- file.
- stat.
- find.
- grep.
- Documentação.
- Busca.
- Metadados.

## 20.4. The River of Pipes

- stdin.
- stdout.
- stderr.
- Pipes.
- Redirecionamentos.
- tee.
- sort.
- uniq.
- wc.
- cut.
- tr.
- xargs.
- sed.
- awk.
- Expressões regulares.
- Processamento textual.

## 20.5. Permission Guardian

- UID e GID.
- Usuários.
- Grupos.
- Ownership.
- chmod.
- chown.
- chgrp.
- Notação octal.
- Notação simbólica.
- Permissões de diretórios.
- umask.
- Sticky bit.
- SUID.
- SGID.
- ACLs.
- sudo.
- Linux capabilities.
- Menor privilégio.

## 20.6. Bash Wizard

- Variáveis.
- Ambiente.
- PATH.
- Quoting.
- Expansão.
- Substituição de comandos.
- Argumentos.
- Exit codes.
- Condicionais.
- Loops.
- Funções.
- Arrays.
- Scripts.
- Tratamento de erros.
- trap.
- Sinais.
- Automação.
- Idempotência.

## 20.7. Process Overlord

- Processos.
- PID.
- PPID.
- Árvores de processos.
- ps.
- top.
- htop.
- jobs.
- fg.
- bg.
- kill.
- nice.
- renice.
- Sinais.
- Processos em background.
- Processos zumbis.
- Threads.
- Escalonamento.

## 20.8. Package Smuggler

- Gerenciamento de pacotes.
- Repositórios.
- Dependências.
- Versões.
- Atualizações.
- Assinaturas.
- apt.
- pacman.
- dnf.
- Compilação básica.
- Bibliotecas.
- Distribuições Linux.

## 20.9. Amber Archives

- Logs.
- journald.
- journalctl.
- Rotação de logs.
- Auditoria.
- Timestamps.
- Correlação de acontecimentos.
- Investigação.
- Diagnóstico de serviços.

## 20.10. The Inode Eater

- Inodes.
- Hard links.
- Links simbólicos.
- Sistemas de arquivos.
- df.
- du.
- lsblk.
- findmnt.
- Mounts.
- Partições.
- Discos.
- Armazenamento.
- Backups.
- Integridade.
- Recuperação.

## 20.11. Memory Leech

- Memória física.
- Memória virtual.
- Páginas.
- Cache.
- Swap.
- OOM.
- free.
- vmstat.
- /proc/meminfo.
- Consumo de recursos.
- Limites.

## 20.12. Ghost of the Daemon

- Daemons.
- Serviços.
- systemd.
- Units.
- Dependências.
- Timers.
- cron.
- Reinicialização.
- Serviços persistentes.
- Configuração.
- Monitoramento.

## 20.13. Midnight Network

- Interfaces.
- Endereçamento IP.
- TCP.
- UDP.
- DNS.
- Portas.
- Rotas.
- Sub-redes.
- ip.
- ss.
- ping.
- curl.
- dig.
- SSH.
- SCP.
- Diagnóstico.
- Firewall.
- tcpdump em ambientes controlados.

## 20.14. Polar Servers

- Administração de servidores.
- SSH.
- Serviços web.
- Nginx.
- TLS.
- Configuração.
- Usuários de serviço.
- Logs.
- Backups.
- Disponibilidade.
- Diagnóstico.
- Automação de manutenção.

## 20.15. Kernel Sanctuary

- Kernel.
- Espaço de usuário.
- System calls.
- /proc.
- /sys.
- /dev.
- Drivers.
- Módulos.
- strace.
- lsof.
- Interação com dispositivos.
- Interrupções conceituais.
- Escalonamento.
- Threads e sincronização.

## 20.16. The First Boot

- Bootloader.
- Kernel.
- initramfs.
- Inicialização.
- Serviços de boot.
- Configuração de inicialização.
- Modos de recuperação.
- Falhas de boot.
- Restauração.

## 20.17. The Virtual Frontier

- Virtualização.
- Hypervisors.
- Máquinas virtuais.
- QEMU.
- KVM.
- Discos virtuais.
- Imagens.
- Snapshots.
- Redes virtuais.
- Isolamento.
- Namespaces.
- Cgroups.
- Introdução a contêineres.

## 20.18. Kernel Panic

- Incidentes complexos.
- Diagnóstico integrado.
- Observabilidade.
- perf.
- iostat.
- vmstat.
- Segurança.
- AppArmor.
- SELinux, em distribuição apropriada.
- Recuperação de sistemas.
- Automação.
- Administração de múltiplos hosts.

Essas trilhas representam o horizonte educacional do projeto, não o escopo obrigatório da primeira versão.

---

# 21. CHEFES E ENCONTROS

Chefes devem representar problemas computacionais.

Não criar batalhas cujo funcionamento seja simplesmente responder perguntas para diminuir uma barra de HP.

Cada confronto deve possuir:

- Contexto narrativo.
- Estado observável.
- Objetivos encadeados.
- Consequências visuais.
- Validação real.
- Possibilidade de investigação.
- Estratégias válidas alternativas.
- Restauração em caso de falha.

## 21.1. The Gatekeeper

Guardião colossal constituído por fechaduras, chaves e portões.

Representa permissões e controle de acesso.

O jogador deve corrigir ownership e permissões sem expor recursos indevidamente.

## 21.2. The Process Overlord

Entidade com vários braços mecânicos e processos subordinados.

Alguns processos são essenciais; outros consomem recursos excessivos.

O jogador deve identificar os processos corretos e restaurar o funcionamento da máquina.

## 21.3. The Log Revenant

Espectro formado por fitas magnéticas, registros antigos e mensagens fragmentadas.

O jogador deve reconstruir acontecimentos a partir de evidências.

## 21.4. The Inode Eater

Parasita que consome a capacidade de criação de arquivos.

O sistema pode possuir espaço livre em bytes e ainda assim não conseguir criar arquivos.

Ensina armazenamento, inodes e diagnóstico.

## 21.5. The Memory Leech

Sanguessuga biomecânica que consome recursos computacionais.

Ensina memória, cache, swap, OOM e investigação de consumo.

## 21.6. The Zombie Congregation

Congregação de pequenos processos espectrais.

Já terminaram suas tarefas, mas ainda possuem entradas na tabela de processos porque não foram coletados pelo processo pai.

O jogador precisa investigar a árvore de processos e resolver corretamente a situação.

Não ensinar que um processo zumbi pode simplesmente ser eliminado com kill como um processo ativo normal.

## 21.7. The Kernel Colossus

Divindade subterrânea formada por placas, barramentos, dispositivos e circuitos ancestrais.

Representa a fronteira entre programas e hardware.

## 21.8. The Network Weaver

Entidade aracnídea composta por antenas, cabos e equipamentos de comunicação.

Representa redes, DNS, rotas, portas e conectividade.

## 21.9. Futuras entidades

Considerar posteriormente:

- Entidades relacionadas a deadlocks.
- Entidades relacionadas a condições de corrida.
- Entidades relacionadas a sistemas de arquivos.
- Entidades relacionadas a falhas de boot.
- Entidades relacionadas a dependências circulares.
- Entidades relacionadas a automações defeituosas.
- Entidades relacionadas a indisponibilidade.

Não expandir o bestiário antes de estabelecer um sistema de encontros reutilizável.

---

# 22. VALIDAÇÃO PEDAGÓGICA

Cada missão deve definir claramente:

- Estado inicial.
- Objetivo.
- Recursos relevantes.
- Técnicas esperadas, quando aplicável.
- Restrições.
- Invariantes.
- Estado final esperado.
- Consequências.
- Dicas.
- Explicação pós-vitória.
- Procedimento de reset.

## 22.1. Resolução livre

Qualquer estratégia que satisfaça os objetivos e preserve as restrições deve ser aceita.

## 22.2. Domínio técnico

Quando o objetivo for aprender uma técnica específica, a missão pode exigir evidências de utilização ou compreensão dessa técnica.

Explicitar essa exigência antes da resolução.

## 22.3. Otimização

Avaliar resultados juntamente com critérios concretos:

- Tempo.
- Consumo de recursos.
- Robustez.
- Segurança.
- Repetibilidade.
- Correção.
- Manutenção.

Não utilizar métricas inventadas.

## 22.4. Exemplo de missão de permissões

O jogador precisa restaurar o acesso a um arquivo de configuração.

Condições:

- Engenheiros conseguem ler e alterar o arquivo.
- Operadores conseguem ler o arquivo.
- Usuários externos não conseguem acessá-lo.
- O serviço continua funcionando.
- Nenhum privilégio excessivo é concedido.
- Arquivos não relacionados permanecem íntegros.

Não aceitar chmod 777 simplesmente porque removeu uma restrição de acesso.

Verificar permissões e acessos efetivos utilizando identidades apropriadas.

## 22.5. Casos adversariais

Testar missões com:

- Arquivos ausentes.
- Diretórios vazios.
- Nomes com espaços.
- Caracteres Unicode.
- Arquivos ocultos.
- Links simbólicos.
- Hard links.
- Diferentes permissões.
- Usuários distintos.
- Processos inesperados.
- Serviços com falha.
- Redes indisponíveis.
- Saídas volumosas.
- Configurações inválidas.

Evitar validadores frágeis que só funcionam quando o jogador segue exatamente uma sequência previamente imaginada.

---

# 23. SISTEMAS COMPLEMENTARES

Inspirar-se na filosofia de Ovelhas Elétricas, mas adaptar os sistemas à natureza de Linux.

Possibilidades futuras:

## Campanha principal

Introdução e progressão narrativa.

## Ecos

Exercícios de consolidação.

## Desafios avançados

Problemas que combinam várias técnicas.

## Pesadelo

Ambientes procedurais e incidentes mais complexos.

## Coliseu

Reencontro com chefes.

## Incidentes de infraestrutura

Investigações envolvendo logs, permissões, processos, serviços e redes.

## Terminal Challenges

Desafios curtos e independentes.

## Laboratórios de segurança

Exclusivamente em ambientes controlados e autorizados.

## Manual Unix/Linux

Base de conhecimento integrada com:

- Explicações.
- Comandos.
- Exemplos.
- Armadilhas.
- Exercícios.
- Comparação de alternativas.
- Referências.

## Sandbox

Ambiente livre para experimentação.

## Revisão espaçada

Reapresentar desafios semelhantes após intervalos adequados.

## Editor de desafios

Permitir futuramente criar e compartilhar missões declarativas.

Esses sistemas não devem ser implementados todos simultaneamente.

---

# 24. MINERAÇÃO DE ASSETS GRATUITOS E OPEN SOURCE

Realize uma pesquisa aprofundada por assets com licenças abertas.

Já existem quatro variedades de pinguins.

Priorize ambientes, objetos e interfaces.

Para cada recurso, informar:

- Nome.
- Autor.
- URL original.
- Licença exata.
- Formato.
- Resolução.
- Elementos incluídos.
- Compatibilidade com high-angle top-down.
- Compatibilidade com Raylib e Godot.
- Uso comercial permitido ou não.
- Necessidade de atribuição.
- Alterações necessárias.
- Prioridade.

Não confundir gratuito com livre.

## 24.1. P0 — Elementos indispensáveis

Pesquisar:

- Pisos industriais.
- Paredes.
- Corredores.
- Cantos.
- Grades.
- Computadores CRT.
- Teclados.
- Workstations.
- Racks de servidores.
- Portas.
- Ícones de arquivos.
- Ícones de pastas.
- Janelas de interface.
- Cursores.
- Fontes monoespaçadas.
- Pequenos efeitos de interação.

Consultas sugeridas:

- CC0 top down sci fi industrial tileset 16x16
- CC0 pixel art retro computer top down props
- CC0 pixel art server rack sprites
- CC0 pixel art filesystem icons
- CC0 top down sci fi animated doors
- CC0 pixel art sci fi GUI UI pack

## 24.2. P1 — Ambientes industriais

Pesquisar:

- Laboratórios científicos.
- Centros de processamento.
- Datacenters.
- Oficinas.
- Fábricas.
- Centrais elétricas.
- Bibliotecas.
- Arquivos.
- Depósitos.
- Instalações subterrâneas.
- Ruínas tecnológicas.
- Cabos.
- Tubulações.
- Circuitos.
- Geradores.
- Elevadores.
- Ferrovias.
- Antenas.
- Radares.
- Switches.
- Roteadores.
- Discos.
- Disquetes.
- Caixas industriais.
- Ferramentas.
- Móveis.

## 24.3. P1 — Ambientes polares e cobertos de neve

Esta categoria é extremamente importante para a identidade do jogo.

Pesquisar:

- Terrenos nevados.
- Vilas de inverno.
- Cidades polares.
- Estações antárticas.
- Bases científicas.
- Observatórios meteorológicos.
- Estações de rádio.
- Geleiras.
- Campos de gelo.
- Cavernas congeladas.
- Lagos congelados.
- Montanhas nevadas.
- Árvores cobertas de neve.
- Cabanas.
- Interiores aconchegantes.
- Instalações industriais congeladas.
- Ferrovias nevadas.
- Depósitos polares.
- Portos congelados.
- Docas.
- Estaleiros.
- Navios quebra-gelo.
- Plataformas de exploração.
- Laboratórios abaixo de geleiras.
- Estruturas abandonadas na neve.

Consultas sugeridas:

- CC0 top down snow tileset 16x16 pixel art
- CC0 winter village RPG tileset
- Free arctic research station pixel art tileset
- CC0 polar sci fi base assets
- CC0 glacier ice cliffs top down tiles
- CC0 ice cave pixel art tileset
- CC0 frozen lake ice water tiles
- CC0 snowy industrial sci fi tileset
- CC0 winter harbor docks top down
- CC0 icebreaker ship top down pixel art
- CC0 snowy railway tileset
- CC0 arctic buildings research outpost

Priorizar assets capazes de estabelecer transições coerentes entre paisagens externas geladas e interiores quentes.

## 24.4. P2 — Interface, áudio e efeitos

Pesquisar:

- Fontes pixeladas.
- Fontes monoespaçadas sem ligaduras.
- Shaders CRT.
- Scanlines.
- Glitch.
- Partículas elétricas.
- Vapor.
- Condensação.
- Neve.
- Nevascas.
- Pegadas.
- Auroras polares.
- Luzes de alerta.
- Sons de digitação.
- Cliques.
- Inicialização de computadores.
- Ambiência de servidores.
- Rádio.
- Vento polar.
- Passos na neve.
- Passos industriais.
- Portas mecânicas.
- Música ambiente retrocomputacional.
- Chiptune melancólico.

## 24.5. Fontes de pesquisa

Investigar:

- Kenney.
- OpenGameArt.
- Itch.io.
- GitHub.
- Godot Asset Library.
- Freesound.
- Outros catálogos legítimos.

Recursos que merecem avaliação inicial:

- Kenney Micro Roguelike.
- Kenney 1-Bit Pack.
- Kenney Roguelike Modern City.
- Kenney Roguelike Indoors.
- Kenney UI Pack Sci-Fi.
- OpenGameArt Sci-Fi Facility Asset Pack.
- OpenGameArt Wintery Tileset.
- OpenGameArt Winter Story.
- OpenGameArt Top Down Season/Environment Tileset.
- JetBrains Mono NL.
- IBM Plex Mono.

Verificar novamente licenças, disponibilidade e compatibilidade antes de incorporar qualquer recurso.

## 24.6. Licenças

Priorizar:

- CC0.
- CC BY.
- OFL.
- MIT.
- BSD.
- zlib.
- Apache 2.0.

Avaliar cuidadosamente licenças copyleft.

Evitar:

- Recursos sem licença explícita.
- Recursos com proibição de modificações.
- Recursos incompatíveis com distribuição pretendida.
- Conteúdo extraído ilegalmente de jogos comerciais.

Criar THIRD_PARTY_ASSETS.md contendo:

- Nome.
- Autor.
- Origem.
- Licença.
- Versão.
- Alterações.
- Atribuição necessária.

Não utilizar imagens de referência artística como assets de produção sem licença adequada.

---

# 25. PRANCHAS DE CONCEITO E DOCUMENTAÇÃO VISUAL

Utilizar as imagens conceituais existentes como referências de composição e atmosfera, quando estiverem disponíveis.

Elas não representam interfaces implementadas nem assets finais.

Produzir documentação visual para:

1. Interface de exploração.
2. Terminal contextual.
3. Terminal fullscreen.
4. Workspace multi-host.
5. Tela de missão.
6. Interface de investigação.
7. Sistema de chefes.
8. Phosphor Village.
9. Amber Archives.
10. Polar Radio Station.
11. Kernel Sanctuary.
12. Frozen Industrial District.
13. Port of Moby.
14. Atlas de assets.
15. Escala dos personagens.
16. Animações em oito direções.
17. Fluxos de interação.
18. Estados de máquinas.
19. Representação de permissões.
20. Topologia de redes virtuais.

As pranchas devem alimentar a implementação, não substituí-la.

Não exigir uma quantidade enorme de mapas desenhados antes de validar o núcleo do jogo.

---

# 26. ORGANIZAÇÃO DO REPOSITÓRIO

Proposta inicial:

    terminal-heroes/
        apps/
            raylib/
            godot/
            cli/
        libs/
            core/
            linuxlab/
            terminal/
            learning/
            campaign/
            world/
        content/
            missions/
            chapters/
            encounters/
            dialogues/
            knowledge/
        environments/
            images/
            manifests/
            provisioning/
        assets/
            sprites/
            tilesets/
            props/
            fonts/
            ui/
            audio/
            shaders/
            maps/
        tests/
            unit/
            integration/
            security/
            acceptance/
            fixtures/
        tools/
        scripts/
        docs/
            adr/
            architecture/
            design/
            curriculum/
            security/
            performance/
            assets/
        CMakeLists.txt
        README.md
        CONTRIBUTING.md
        SECURITY.md
        THIRD_PARTY_ASSETS.md
        CHANGELOG.md

A estrutura deve ser ajustada conforme necessidades concretas.

Não criar centenas de diretórios vazios ou abstrações que ainda não possuem responsabilidades reais.

Os protótipos gráficos podem existir temporariamente até a decisão de frontend.

---

# 27. QUALIDADE ARQUITETÔNICA

Estabelecer desde cedo:

- Dependências explícitas.
- Separação de módulos.
- Ownership claro.
- RAII.
- Tratamento de erros.
- Logging estruturado.
- Timeouts.
- Interfaces testáveis.
- Destruição segura de processos.
- Configurações declarativas.
- Documentação de decisões.

Evitar:

- God objects.
- Funções excessivamente grandes.
- Dependências circulares.
- Estado global desnecessário.
- Ponteiros sem ownership claro.
- Lógica de missão misturada com renderização.
- Invocação de processos espalhada pelo código.
- Duplicação de validação.
- Implementações paralelas desnecessárias.

Criar testes de arquitetura progressivamente.

Considerar métricas como:

- Complexidade ciclomática.
- Tamanho das funções.
- Tamanho dos arquivos.
- Número de parâmetros.
- Ciclos entre módulos.
- Violações de dependências.
- Crescimento da dívida técnica.

Limites iniciais indicativos:

- Complexidade ciclomática: 15.
- Funções: 80 linhas.
- Parâmetros: 6.
- Arquivos: 800 linhas.
- Ciclos arquitetônicos: 0.

Esses limites devem orientar revisões, não incentivar refatorações artificiais apenas para manipular métricas.

---

# 28. TESTES

## 28.1. Testes unitários

Testar:

- Context Router.
- Session Manager.
- Input Router.
- Modelo de missão.
- Progressão.
- Estado do terminal.
- Projeção visual.
- Configuração de ambientes.
- Validação de manifests.
- Tratamento de erros.

## 28.2. Testes de integração

Utilizar ambientes Linux reais quando a semântica real for relevante.

Testar:

- Inicialização de VM.
- Comunicação com QMP.
- Console serial.
- PTY.
- Criação de sessão.
- Execução interativa.
- Encerramento.
- Restauração.
- Permissões.
- Usuários.
- Serviços.
- Rede.
- Persistência.

Não substituir Linux real por mocks e posteriormente afirmar que o laboratório foi validado.

Mocks são adequados para testar lógica isolada, não para comprovar semântica de sistemas operacionais.

## 28.3. Testes de terminal

- Saída ANSI.
- Cursor.
- UTF-8.
- Redimensionamento.
- Alternate screen.
- Teclas especiais.
- Aplicações TUI.
- Scrollback.
- Saídas grandes.
- Clipboard.
- Sequências incompletas.
- Encerramento inesperado.
- Sessões desconectadas.

## 28.4. Testes de segurança

- Isolamento do host.
- Acesso a arquivos externos.
- Acesso a sockets administrativos.
- Limites de recursos.
- Encerramento de processos.
- Path traversal.
- Conteúdo malformado.
- Saída excessiva.
- Injeção de argumentos.
- Manipulação de estado.
- Importações não confiáveis.

## 28.5. Testes de aceitação

Validar jornadas completas:

- Jogador iniciante.
- Jogador experiente.
- Jogador que utiliza estratégias alternativas.
- Jogador que comete erros.
- Jogador que interrompe a missão.
- Jogador que restaura o ambiente.
- Jogador que utiliza o terminal fullscreen.
- Jogador que alterna entre exploração e terminal.

---

# 29. MÉTRICAS E PERFORMANCE

As metas iniciais são propostas, não resultados medidos.

## 29.1. Metas de frontend

- 60 FPS em hardware de referência.
- Orçamento de aproximadamente 16,67 ms por frame.
- Eco de teclado local p95 inferior ou igual a 50 ms.
- Reabertura de sessão ativa inferior ou igual a 100 ms.
- Scrollback inicial configurável de 10.000 linhas.
- Até quatro sessões simultâneas no MVP, se os testes justificarem.
- Zero travamentos críticos conhecidos antes de distribuição.

## 29.2. Medições

Medir separadamente:

- Renderização.
- Processamento do terminal.
- Input.
- Latência PTY.
- Tempo de inicialização de ambientes.
- Consumo de memória.
- Consumo de CPU.
- Crescimento de discos diferenciais.
- Tempo de restauração.
- Quantidade de processos.
- Atualização das sondas.
- Impacto de saídas volumosas.

Não bloquear a thread gráfica enquanto uma VM inicializa.

Não executar operações potencialmente longas diretamente no game loop.

## 29.3. Recursos das VMs

Inicialmente:

- Uma VM ativa para missões simples.
- VMs headless.
- Um número reduzido de vCPUs.
- Memória configurável.
- Inicialização sob demanda.
- Encerramento ou suspensão quando apropriado.

Avaliar perfis de 512 MiB e 1 GiB para distribuições mínimas, sem assumir que são suficientes para todas as missões.

Não inicializar todos os computadores do mundo simultaneamente.

Uma região gráfica não precisa corresponder a uma VM ativa permanentemente.

## 29.4. Métricas educacionais

Avaliar:

- Conclusão de missões.
- Tempo de resolução.
- Dependência de dicas.
- Taxa de abandono.
- Retenção.
- Transferência de conhecimento.
- Estratégias utilizadas.
- Segurança operacional.
- Qualidade de scripts.
- Capacidade de investigação.

Não coletar telemetria externa sem consentimento.

Priorizar métricas locais.

---

# 30. ROADMAP

## Fase 0 — Genesis

Objetivo: estabelecer as fundações.

Entregas:

- Auditoria dos assets existentes.
- Pesquisa técnica.
- Estrutura mínima do repositório.
- ADRs iniciais.
- Modelo de ameaças.
- Protótipo de execução Linux isolada.
- Protótipo de terminal.
- Avaliação Raylib/Godot.

## Fase 1 — The First Shell

Objetivo: construir um terminal funcional.

Entregas:

- Emulação.
- Transporte.
- PTY ou console serial.
- Input.
- Cursor.
- ANSI.
- UTF-8.
- Sessões persistentes.
- Redimensionamento.
- Encerramento.
- Testes fundamentais.

## Fase 2 — Penguin Virtual Machine

Objetivo: integrar uma VM real.

Entregas:

- Imagem Linux mínima.
- QEMU headless.
- Console serial.
- QMP.
- Disco diferencial.
- Inicialização assíncrona.
- Restauração.
- Limites de recursos.
- Isolamento.

## Fase 3 — The Penguin Village

Objetivo: construir a primeira região gráfica.

Entregas:

- Importação dos quatro pinguins.
- Movimentação em oito direções.
- Câmera.
- Colisões.
- NPCs.
- Computador interativo.
- Mapa pequeno.
- Estética de terminal.
- Elementos polares.

## Fase 4 — Contextual Terminal

Objetivo: conectar os dois mundos.

Entregas:

- TerminalContext.
- ContextRouter.
- Sessões associadas a entidades.
- Terminal docked.
- Terminal fullscreen.
- Input Router.
- Painel de missão.
- Preservação da sessão.
- Eventos de interação.

## Fase 5 — The Permission Gate

Objetivo: entregar a primeira vertical slice completa.

Entregas:

- Primeira missão real de permissões.
- Usuários e grupos reais.
- Estado inicial determinístico.
- Terminal funcional.
- Validação.
- Consequências gráficas.
- Restauração.
- Dicas.
- Save.
- Testes.

## Fase 6 — Terminal Heroes Alpha

Objetivo: ampliar a campanha básica.

Entregas:

- Navegação.
- Arquivos.
- Pipes.
- Processamento textual.
- Permissões.
- Primeiros NPCs especializados.
- Primeiro chefe.
- Documentação.

## Fase 7 — Beyond the Shell

Objetivo: introduzir administração e servidores.

- Processos.
- Serviços.
- Bash.
- Automação.
- Redes.
- SSH.
- Múltiplos ambientes.
- Investigações.

## Fase 8 — The Linux Laboratory

Objetivo: aprofundamento científico.

- Kernel.
- Memória.
- Armazenamento.
- Concorrência.
- Boot.
- Virtualização.
- Segurança.
- Recuperação.
- Sandbox.
- Desafios avançados.

Não iniciar simultaneamente todas essas fases.

---

# 31. PRIMEIRA VERTICAL SLICE OBRIGATÓRIA

## Terminal Heroes — The Permission Gate

O primeiro protótipo jogável precisa provar a filosofia inteira com o menor escopo razoável.

Cenário:

Uma pequena estação polar.

Uma sala.

Uma porta bloqueada.

Um computador CRT.

Um NPC.

Um pinguim controlável.

Uma máquina Linux isolada.

Narrativa:

A porta da oficina deixou de funcionar após uma alteração incorreta nas permissões de um arquivo de configuração.

O jogador deve caminhar até a máquina, conversar com o NPC e abrir seu terminal.

O terminal deve abrir no contexto correto.

O jogador investiga e corrige o problema.

O motor verifica os acessos efetivos.

Se os objetivos forem satisfeitos:

- A porta abre.
- A luz muda de vermelho para verde.
- O NPC reage.
- A missão termina.
- O progresso é salvo.

Se o jogador conceder permissões excessivas, a missão não deve ser considerada correta.

## Critérios de aceitação

- O pinguim se movimenta em oito direções.
- Os sprites são renderizados corretamente.
- A colisão da porta funciona.
- O computador pode ser acessado.
- O terminal abre dentro do jogo.
- A sessão executa comandos Linux reais.
- O ambiente está isolado.
- O contexto identifica a missão.
- O jogador pode ocultar e reabrir o terminal.
- A sessão permanece ativa enquanto o jogo estiver em execução.
- O input não movimenta o personagem durante a digitação.
- O validador observa o estado real.
- Diferentes soluções válidas são aceitas.
- Permissões excessivas são rejeitadas.
- A porta reage ao resultado.
- O ambiente pode ser restaurado.
- O host permanece protegido.

Essa vertical slice é mais importante do que criar imediatamente cinquenta fases, vinte chefes ou dezenas de mapas.

---

# 32. PRIMEIRAS CINCO MISSÕES

Depois de validar a infraestrutura, considere:

## Missão 1 — Who Am I?

O jogador acorda em Phosphor Village.

Aprende:

- whoami.
- pwd.
- ls.
- cd.
- man.

Objetivo: descobrir sua identidade e encontrar a oficina.

## Missão 2 — The Forgotten Manual

Um manual desapareceu entre os diretórios.

Aprende:

- ls -a.
- find.
- cat.
- Caminhos.
- Arquivos ocultos.

Objetivo: recuperar o documento correto.

## Missão 3 — A Home for Everything

A oficina está desorganizada.

Aprende:

- mkdir.
- cp.
- mv.
- touch.

Objetivo: reorganizar arquivos preservando informações importantes.

## Missão 4 — The Permission Gate

A biblioteca ou oficina está bloqueada.

Aprende:

- ls -l.
- stat.
- id.
- groups.
- chmod.
- chown.

Objetivo: restaurar acessos corretos.

## Missão 5 — The Silent Radio

A estação polar de rádio deixou de funcionar.

Aprende progressivamente:

- Inspeção de serviços.
- Logs.
- Configuração.
- Diagnóstico.
- Recuperação.

A missão deve estar posicionada em um ponto adequado da curva de aprendizado.

Não exigir conhecimento de systemd de um jogador que acabou de aprender cd sem fornecer preparação suficiente.

---

# 33. PREPARAÇÃO PARA OF PENGUIN AND SHEEP

Preservar compatibilidade artística e arquitetônica com o futuro crossover.

## Moby Dock

Gigantesca baleia azul biomecânica que transporta contêineres.

Representa:

- Images.
- Containers.
- Dockerfile.
- Volumes.
- Networks.
- Docker Compose.
- Registries.

Personalidade paciente e filosófica.

Diálogo:

“Coloque a carga nas minhas costas. Eu aguento.”

## Captain Kube

Pinguim navegador veterano e excêntrico.

Sobretudo naval azul, chapéu de capitão, leme de sete raios e instrumentos tecnológicos.

Representa:

- Clusters.
- Nodes.
- Pods.
- Deployments.
- Services.
- Replicas.
- Control plane.
- Scheduler.
- Reconciliação.
- Autoscaling.

Seu maior pesadelo é que o estado real da frota não corresponda ao estado desejado.

Diálogo:

“TRÊS RÉPLICAS! EU PEDI TRÊS RÉPLICAS!”

## The Great Reconciliation

Futuro confronto integrado em que uma tempestade provoca indisponibilidade de serviços, perda de comunicação e falhas de infraestrutura.

O jogador deve combinar Linux, PostgreSQL, Docker e Kubernetes para recuperar o sistema.

Esses conceitos são contexto para decisões de extensibilidade.

Não implementar o crossover agora.

---

# 34. DOCUMENTAÇÃO OBRIGATÓRIA

Criar progressivamente:

- README.md.
- Guia de instalação.
- Guia de desenvolvimento.
- Guia de execução.
- Guia de assets.
- Guia de criação de missões.
- GDD.
- Documento de arquitetura.
- Documento de segurança.
- Modelo de ameaças.
- Currículo Linux.
- Roadmap.
- Changelog.
- Registro de licenças.
- ADRs.

Produzir diagramas Mermaid de:

- Arquitetura de componentes.
- Dependências de módulos.
- Ciclo de vida de uma VM.
- Ciclo de vida de uma sessão.
- Invocação contextual.
- Input Router.
- Validação de missão.
- Projeção do estado Linux.
- Topologia virtual.
- Persistência.
- Restauração de ambientes.
- Fronteiras de segurança.

Não produzir documentação que descreva funcionalidades inexistentes como já implementadas.

Diferenciar:

- Implementado.
- Testado.
- Proposto.
- Experimental.
- Planejado.
- Não suportado.

---

# 35. INSTRUÇÕES DE EXECUÇÃO PARA O AGENTE

Antes de modificar o projeto:

1. Inspecione todo o repositório existente.
2. Examine os assets disponíveis.
3. Identifique ferramentas instaladas.
4. Identifique o sistema operacional de desenvolvimento.
5. Verifique a disponibilidade de virtualização.
6. Verifique dependências.
7. Pesquise documentação oficial atual.
8. Analise riscos.
9. Registre hipóteses.
10. Crie um plano de execução verificável.

Caso o projeto esteja vazio, estabeleça sua fundação.

Caso já existam componentes, preserve o trabalho válido.

Não sobrescreva assets originais.

Não apague modificações locais do desenvolvedor.

Não faça commits, pushes ou alterações remotas sem autorização.

Não instale ferramentas globalmente nem realize ações administrativas no host sem autorização explícita.

Não execute experimentos perigosos fora dos laboratórios.

Não invente resultados de testes.

Não afirme ter executado máquinas virtuais quando o ambiente não permite virtualização.

Não esconda falhas de compilação.

Não confunda um mockup com uma implementação funcional.

Não crie milhares de linhas de código boilerplate sem testar o núcleo técnico.

Priorize entregas pequenas, compiláveis e verificáveis.

---

# 36. ESCOPO DA PRIMEIRA EXECUÇÃO

Não tente construir Terminal Heroes inteiro em uma única execução.

A prioridade inicial é Project Genesis.

## Entrega P0

- Inspecionar os assets existentes.
- Definir uma arquitetura inicial.
- Pesquisar e avaliar bibliotecas.
- Criar documentação fundadora.
- Registrar decisões.
- Estabelecer a estrutura mínima do projeto.
- Criar uma interface de laboratório Linux.
- Implementar um backend inicial adequado.
- Estabelecer uma sessão interativa segura.
- Criar testes fundamentais.

## Entrega P1

- Integrar emulação de terminal.
- Construir o protótipo Raylib ou Godot selecionado.
- Renderizar pelo menos um dos pinguins existentes.
- Implementar movimento em oito direções.
- Construir uma pequena região de teste.
- Implementar troca de foco.

## Entrega P2

- Integrar QEMU.
- Criar imagem Linux reproduzível.
- Controlar VM.
- Estabelecer console serial.
- Criar disco diferencial.
- Restaurar o laboratório.

## Entrega P3

- Implementar terminal contextual.
- Construir The Permission Gate.
- Validar estados reais.
- Projetar consequências gráficas.
- Documentar e testar a vertical slice.

Se não for possível concluir todas as entregas:

- Priorize a segurança.
- Priorize o funcionamento do núcleo.
- Deixe o projeto compilável.
- Documente bloqueios.
- Registre o trabalho restante.
- Não anuncie como pronta uma funcionalidade incompleta.

---

# 37. RELATÓRIO FINAL DE IMPLEMENTAÇÃO

Ao concluir cada etapa, apresentar:

1. O que foi encontrado no repositório.
2. Assets disponíveis.
3. Decisões arquitetônicas.
4. Bibliotecas avaliadas.
5. Justificativa da engine gráfica escolhida.
6. Funcionalidades implementadas.
7. Arquivos modificados.
8. Testes executados.
9. Resultados reais.
10. Testes não executados.
11. Problemas de segurança encontrados.
12. Limitações de plataforma.
13. Métricas efetivamente medidas.
14. Licenças incorporadas.
15. Estado da vertical slice.
16. Próximos passos.
17. Questões que ainda dependem de decisão humana.

O critério de sucesso não é o número de linhas de código.

É a existência de uma experiência pequena, funcional e segura que demonstre que um pinguim pode habitar um mundo gráfico, abrir um terminal contextual, executar comandos em Linux real e modificar esse mundo através de conhecimento técnico.

---

# 38. MANIFESTO FINAL

Em algum lugar, nas profundezas de uma máquina esquecida, existe uma civilização de pequenos pinguins.

Eles construíram suas casas entre diretórios, seus mercados entre repositórios e suas cidades ao redor de servidores ancestrais.

Seus sábios estudam o kernel.

Seus comerciantes transportam dependências.

Seus feiticeiros escrevem scripts.

Seus fantasmas continuam executando tarefas muito depois que todos os outros foram embora.

Mas nem todas as máquinas funcionam como deveriam.

Processos esquecidos consomem recursos.

Portas permanecem trancadas.

Serviços desaparecem durante a madrugada.

Registros contradizem acontecimentos.

Colônias inteiras perdem contato umas com as outras.

Além das janelas aquecidas, a neve continua caindo.

Você é apenas um pequeno pinguim diante de um terminal.

Não possui uma espada lendária.

Não possui poderes sobrenaturais.

Possui um cursor piscando, ferramentas desconhecidas e a possibilidade de aprender.

Explore.

Investigue.

Compreenda.

Automatize.

Reconstrua.

Porque, neste mundo, conhecimento é poder.

E todo herói começa com um comando.

    penguin@antarctica:~$ whoami

**TERMINAL HEROES**

**Every command is an adventure.**

Que os pinguins continuem executando.
