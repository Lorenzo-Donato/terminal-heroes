#pragma once

#include <string>
#include <vector>

// Peças POSIX compartilhadas pelos adaptadores de processo e de terminal. Interno a processo/.
namespace th::processo::detalhe {

// Dono de um descritor de arquivo: fecha ao sair de escopo.
class Descritor {
public:
    Descritor() = default;
    explicit Descritor(int fd) noexcept : fd_(fd) {}
    Descritor(const Descritor&) = delete;
    Descritor& operator=(const Descritor&) = delete;
    Descritor(Descritor&& outro) noexcept : fd_(outro.soltar()) {}
    Descritor& operator=(Descritor&& outro) noexcept;
    ~Descritor() { fechar(); }

    [[nodiscard]] int get() const noexcept { return fd_; }
    [[nodiscard]] bool aberto() const noexcept { return fd_ >= 0; }
    int soltar() noexcept;
    void fechar() noexcept;

private:
    int fd_ = -1;
};

// argv terminado em nullptr para execvp. Os ponteiros valem enquanto `argumentos` existir.
std::vector<char*> argvDe(const std::vector<std::string>& argumentos);

// Código de saída de um status de waitpid: o próprio código, ou 128 + sinal.
int codigoDe(int status) noexcept;

// Ignora SIGPIPE no processo, uma vez: escrever para um filho que saiu vira erro, não derruba o labd.
void ignorarSigpipe();

} // namespace th::processo::detalhe
