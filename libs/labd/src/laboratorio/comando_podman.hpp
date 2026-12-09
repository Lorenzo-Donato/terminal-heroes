#pragma once

#include <string>
#include <vector>

// Único lugar do labd que conhece a linha de comando do Podman (ADR 0004 e 0005).
// Cada função devolve um vetor de argumentos para execvp; nada passa por um shell.
namespace th::laboratorio {

struct Limites {
    int memoriaMiB = 256;
    int processos = 128;
    int milesimosDeCpu = 1000; // 1000 = 1 CPU
};

struct EspecificacaoLaboratorio {
    std::string nome;   // validado por nucleo::nomeLaboratorioValido
    std::string imagem; // validado por nucleo::imagemValida
    Limites limites;
};

// Cria o contêiner em segundo plano, sem rede, sem volumes, com limites e capacidades mínimas.
// Lança std::invalid_argument se o nome, a imagem ou os limites forem inválidos.
std::vector<std::string> argumentosCriar(const EspecificacaoLaboratorio& especificacao);

// Executa um comando como `usuario` dentro do laboratório. `interativo` pede um PTY (-it).
// O comando é passado como vetor; o primeiro elemento não pode começar com '-'.
std::vector<std::string> argumentosExecutar(const std::string& nome, const std::string& usuario,
                                            const std::vector<std::string>& comando, bool interativo);

// Remove o laboratório imediatamente, mesmo em execução.
std::vector<std::string> argumentosRemover(const std::string& nome);

} // namespace th::laboratorio
