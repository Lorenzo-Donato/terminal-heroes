#pragma once

#include <string>
#include <string_view>
#include <vector>

// Único lugar do labd que conhece a linha de comando do Podman (ADR 0004 e 0005).
// Cada função devolve um vetor de argumentos para execvp; nada passa por um shell.
namespace th::laboratorio {

inline constexpr std::string_view programaPodman = "podman";

struct Limites {
    int memoriaMiB = 256;
    int processos = 128;
    int milesimosDeCpu = 1000; // 1000 = 1 CPU
    int discoMiB = 128;        // teto de cada área gravável (tmpfs); a raiz é só leitura
};

// Teto fixo de descritores abertos por processo no laboratório, além dos Limites.
inline constexpr int descritoresAbertos = 1024;

// Rótulo que marca os contêineres criados pelo labd. Antes de reusar ou remover um contêiner pelo
// nome, o labd confere que ele tem este rótulo.
inline constexpr std::string_view chaveRotulo = "terminal-heroes";
inline constexpr std::string_view valorRotulo = "laboratorio";

// Áreas graváveis do laboratório, cada uma um tmpfs com teto de Limites::discoMiB. O resto do
// sistema de arquivos é só leitura, o que dá ao laboratório uma cota de disco de verdade mesmo
// no Podman rootless (onde --storage-opt size= quase nunca funciona). O conteúdo da imagem é
// copiado para o tmpfs na criação, com dono e permissões.
inline constexpr std::string_view areasGravaveis[] = {"/home", "/srv", "/tmp", "/var/tmp"};

struct EspecificacaoLaboratorio {
    std::string nome;   // validado por nucleo::nomeLaboratorioValido
    std::string imagem; // validado por nucleo::imagemValida
    Limites limites;
    std::string host{}; // nome no prompt; vazio = o nome do laboratório. Validado por nucleo::hostValido

};

// Cria o contêiner em segundo plano, sem rede, sem volumes, com limites e capacidades mínimas.
// Lança std::invalid_argument se o nome, a imagem ou os limites forem inválidos.
std::vector<std::string> argumentosCriar(const EspecificacaoLaboratorio& especificacao);

// Executa um comando como `usuario` dentro do laboratório. `interativo` pede um PTY (-it).
// O comando é passado como vetor; o primeiro elemento não pode começar com '-'.
std::vector<std::string> argumentosExecutar(const std::string& nome, const std::string& usuario,
                                            const std::vector<std::string>& comando, bool interativo, bool naRaiz = false);

// Abre um shell de login interativo (bash --login) como `usuario`, com PTY e TERM definido.
// É a sessão de terminal do jogador (M2): o diretório inicial é o WORKDIR da imagem.
std::vector<std::string> argumentosSessao(const std::string& nome, const std::string& usuario);

// Remove o laboratório imediatamente, mesmo em execução.
std::vector<std::string> argumentosRemover(const std::string& nome);

// Remove pelo ID completo (64 dígitos hexadecimais), o que o labd conferiu antes com Inspecionar.
std::vector<std::string> argumentosRemoverPorId(const std::string& id);

// Escreve "<id> <valor do rótulo terminal-heroes>" do contêiner `nome`.
std::vector<std::string> argumentosInspecionar(const std::string& nome);

struct Inspecao {
    std::string id;
    bool doJogo = false; // tem o rótulo terminal-heroes=laboratorio
};

// Lê a saída de argumentosInspecionar. Lança std::invalid_argument se ela não tiver um ID válido.
Inspecao lerInspecao(std::string_view saida);

// Escreve "true" se o contêiner `nome` está rodando, "false" se parou.
std::vector<std::string> argumentosRodando(const std::string& nome);

// Escreve se o Podman roda rootless e o mapa de UIDs do namespace de usuário.
std::vector<std::string> argumentosAmbiente();

// Confirma, pela saída de argumentosAmbiente, que o Podman é rootless de verdade: ele diz que é,
// o mapa de UIDs existe, o root do contêiner é um usuário comum do host e nenhum UID do contêiner
// vira o root do host.
[[nodiscard]] bool rootlessConfirmado(std::string_view saida);

// Sai com 0 se o laboratório existe e 1 se não existe.
std::vector<std::string> argumentosExiste(const std::string& nome);

// Lista, um por linha, os nomes de todos os laboratórios criados pelo labd (rótulo terminal-heroes).
std::vector<std::string> argumentosListar();

// Constrói a imagem `tag` a partir de `contexto`, que precisa ser um caminho absoluto.
std::vector<std::string> argumentosConstruirImagem(const std::string& tag, const std::string& contexto);

// Sai com 0 se a imagem existe localmente.
std::vector<std::string> argumentosImagemExiste(const std::string& tag);

} // namespace th::laboratorio
