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
};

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
                                            const std::vector<std::string>& comando, bool interativo);

// Abre um shell de login interativo (bash --login) como `usuario`, com PTY e TERM definido.
// É a sessão de terminal do jogador (M2): o diretório inicial é o WORKDIR da imagem.
std::vector<std::string> argumentosSessao(const std::string& nome, const std::string& usuario);

// Remove o laboratório imediatamente, mesmo em execução.
std::vector<std::string> argumentosRemover(const std::string& nome);

// Sai com 0 se o laboratório existe e 1 se não existe.
std::vector<std::string> argumentosExiste(const std::string& nome);

// Lista, um por linha, os nomes de todos os laboratórios criados pelo labd (rótulo terminal-heroes).
std::vector<std::string> argumentosListar();

// Constrói a imagem `tag` a partir de `contexto`, que precisa ser um caminho absoluto.
std::vector<std::string> argumentosConstruirImagem(const std::string& tag, const std::string& contexto);

// Sai com 0 se a imagem existe localmente.
std::vector<std::string> argumentosImagemExiste(const std::string& tag);

} // namespace th::laboratorio
