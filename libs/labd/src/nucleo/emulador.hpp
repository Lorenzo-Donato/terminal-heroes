#pragma once

#include "nucleo/terminal.hpp"

#include <cstdint>
#include <string>
#include <string_view>
#include <vector>

// Porta do emulador de terminal (ADR 0003): transforma os bytes do PTY numa grade de células.
// O adaptador real usa a libghostty-vt (vt/); o frontend nunca recebe bytes crus, só a grade.
// Só biblioteca padrão.
namespace th::nucleo {

struct Cor {
    std::uint8_t r = 0;
    std::uint8_t g = 0;
    std::uint8_t b = 0;
    bool padrao = true; // true: o frontend usa a cor padrão do tema (texto ou fundo)

    friend bool operator==(const Cor&, const Cor&) = default;
};

// Bits de Celula::estilo.
enum Estilo : std::uint8_t {
    negrito = 1u << 0,
    italico = 1u << 1,
    fraco = 1u << 2,
    sublinhado = 1u << 3,
    inverso = 1u << 4,
    riscado = 1u << 5,
    invisivel = 1u << 6,
};

struct Celula {
    std::string texto;         // grafema em UTF-8; vazio = célula em branco
    std::uint8_t largura = 1;  // 1 normal, 2 caractere largo, 0 continuação de um caractere largo
    std::uint8_t estilo = 0;   // combinação de Estilo
    Cor frente;
    Cor fundo;

    friend bool operator==(const Celula&, const Celula&) = default;
};

struct Cursor {
    std::uint16_t coluna = 0;
    std::uint16_t linha = 0;
    bool visivel = true;

    friend bool operator==(const Cursor&, const Cursor&) = default;
};

// Onde a vista está no histórico (scrollback), contado em linhas a partir do topo do histórico.
struct Rolagem {
    std::uint64_t total = 0;        // histórico + tela
    std::uint64_t deslocamento = 0; // primeira linha visível
    std::uint64_t visivel = 0;      // linhas na tela

    // true quando a vista mostra o fim, onde o programa escreve.
    [[nodiscard]] bool noFim() const noexcept { return deslocamento + visivel >= total; }

    friend bool operator==(const Rolagem&, const Rolagem&) = default;
};

struct Grade {
    TamanhoTerminal tamanho;
    std::vector<std::vector<Celula>> linhas; // tamanho.linhas linhas de tamanho.colunas células
    Cursor cursor;
    Rolagem rolagem;
    bool alternativa = false;

    // Texto de uma linha, sem espaços à direita: útil em testes e na validação.
    [[nodiscard]] std::string textoDaLinha(std::size_t linha) const {
        std::string texto;
        for (const Celula& c : linhas.at(linha)) {
            if (c.largura != 0) {
                texto += c.texto.empty() ? std::string(" ") : c.texto;
            }
        }
        return texto.erase(texto.find_last_not_of(' ') + 1);
    }

    // Todas as linhas, separadas por '\n'.
    [[nodiscard]] std::string texto() const {
        std::string tudo;
        for (std::size_t i = 0; i < linhas.size(); ++i) {
            tudo += textoDaLinha(i);
            tudo += '\n';
        }
        return tudo;
    }
};

// Ocorrência selecionada numa busca no histórico (a busca é da própria biblioteca de terminal).
struct ResultadoBusca {
    std::int64_t linha = -1;       // linha no histórico (0 = topo, como Rolagem); -1 = nenhuma
    std::uint16_t coluna = 0;      // primeira coluna
    std::uint16_t comprimento = 0; // colunas na primeira linha da ocorrência
    std::size_t indice = 0;        // de 1 (a mais antiga) a total, em ordem de leitura
    std::size_t total = 0;         // ocorrências na tela ativa e no seu histórico
};

class EmuladorTerminal {
public:
    EmuladorTerminal() = default;
    EmuladorTerminal(const EmuladorTerminal&) = delete;
    EmuladorTerminal& operator=(const EmuladorTerminal&) = delete;
    virtual ~EmuladorTerminal() = default;

    // Interpreta bytes vindos do PTY (texto, sequências de escape, controles).
    virtual void alimentar(std::string_view bytes) = 0;

    // Lança std::invalid_argument se o tamanho for inválido.
    virtual void redimensionar(TamanhoTerminal tamanho) = 0;

    // Move a vista pelo histórico: linhas < 0 sobe, > 0 desce, sem passar do topo nem do fim.
    // Devolve true se a vista mudou.
    virtual bool rolar(std::int32_t linhas) = 0;

    // Volta a vista ao fim, onde o programa escreve. Devolve true se a vista mudou.
    virtual bool rolarParaFim() = 0;

    // Fotografia da tela visível (a parte do histórico onde a vista está).
    [[nodiscard]] virtual Grade grade() = 0;

    // Só a posição da vista no histórico, sem montar a grade (barato: vale chamar a cada leitura).
    [[nodiscard]] virtual Rolagem rolagem() = 0;

    // Seleciona a ocorrência seguinte de `termo` (maiúsculas e minúsculas ASCII iguais): para cima
    // vai ao conteúdo mais antigo, para baixo ao mais novo, dando a volta. Rola a vista até ela se
    // não estiver visível. Termo vazio ou sem ocorrência: linha -1.
    [[nodiscard]] virtual ResultadoBusca buscar(std::string_view termo, bool paraCima) = 0;

    // Bytes para colar `texto` como o programa espera agora: entre ESC[200~ e ESC[201~ se ele
    // ligou o bracketed paste (modo 2004), sem bytes de controle que injetem comandos.
    [[nodiscard]] virtual std::string codificarColagem(std::string texto) = 0;

    // Bytes que o terminal precisa devolver ao programa (respostas a consultas como a posição do
    // cursor). Esvazia a fila a cada chamada.
    [[nodiscard]] virtual std::string respostas() = 0;
};

} // namespace th::nucleo
