#pragma once

#include "nucleo/processo.hpp"
#include "nucleo/terminal.hpp"

#include <chrono>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

// Interface comum dos backends de laboratório (ADR 0004 e 0007).
// Podman agora; QEMU no M6. Quem usa um laboratório não sabe qual backend está por trás.
namespace th::laboratorio {

inline constexpr std::size_t limiteSaidaPadrao = 1024 * 1024;

class ErroLaboratorio : public std::runtime_error {
public:
    using std::runtime_error::runtime_error;
};

struct Execucao {
    std::string usuario;               // validado por nucleo::usuarioValido
    std::vector<std::string> comando;  // vetor de argumentos, nunca uma string de shell
    std::string entrada;               // stdin opcional
    std::chrono::milliseconds prazo{std::chrono::seconds(10)};
    std::size_t limiteSaida = limiteSaidaPadrao;
    bool naRaiz = false;
};

class Laboratorio {
public:
    Laboratorio() = default;
    Laboratorio(const Laboratorio&) = delete;
    Laboratorio& operator=(const Laboratorio&) = delete;
    virtual ~Laboratorio() = default;

    [[nodiscard]] virtual const std::string& nome() const noexcept = 0;
    [[nodiscard]] virtual bool existe() = 0;

    // Cria o laboratório no estado inicial. Lança ErroLaboratorio se já existir ou se o backend falhar.
    virtual void criar() = 0;

    // Executa um comando não interativo como `execucao.usuario`. O resultado do comando,
    // inclusive código diferente de zero, volta ao chamador; só falhas do backend lançam.
    virtual nucleo::ResultadoProcesso executar(const Execucao& execucao) = 0;

    // Abre uma sessão de terminal interativa (shell de login) como `usuario`. O estado do shell
    // (diretório atual, variáveis, processos em primeiro plano) persiste entre comandos.
    // Lança ErroLaboratorio se o laboratório não existir.
    virtual std::unique_ptr<nucleo::CanalTerminal> abrirSessao(const std::string& usuario,
                                                               nucleo::TamanhoTerminal tamanho) = 0;

    // Volta ao estado inicial, descartando tudo o que o jogador fez.
    virtual void reiniciar() = 0;

    // Remove o laboratório. Não faz nada se ele não existir.
    virtual void remover() = 0;
};

} // namespace th::laboratorio
