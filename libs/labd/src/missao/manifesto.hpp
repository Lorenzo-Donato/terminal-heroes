#pragma once

#include <map>
#include <optional>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

// Manifesto declarativo de uma missão (ADR 0006): o laboratório, quem joga, como preparar o estado
// inicial e como conferir cada objetivo pelo acesso efetivo, de fora da sessão do jogador.
// Os manifestos ficam em content/missions/*.json e são embutidos no labd na compilação.
namespace th::missao {

class ErroManifesto : public std::invalid_argument {
public:
    using std::invalid_argument::invalid_argument;
};

// Um comando rodado como `como` no laboratório, sem shell, com stdin opcional.
struct Passo {
    std::string como;
    std::vector<std::string> comando;
    std::string entrada;
};

enum class Espera { Sucesso, Falha };

// Confere uma coisa pelo resultado de um comando rodado como outra identidade: por exemplo,
// "visitante não consegue ler o arquivo" é `cat arquivo` como visitante esperando falha.
struct Verificacao {
    Passo passo;
    Espera espera = Espera::Sucesso;
    std::optional<std::string> saida; // se presente, o stdout precisa ser exatamente este
    // Verificação como root que pode seguir links do jogador ("segue_links": true no manifesto). Sem
    // isso, um caminho desviado por link reprova a verificação (ver validador.hpp).
    bool segueLinks = false;
    // Verificação de estado vivo (por exemplo processo em execução): exigida no laboratório ativo,
    // ignorada ao conferir uma cópia de checkpoint que restaura apenas arquivos.
    bool aoVivo = false;
};

struct Objetivo {
    std::string texto;
    std::vector<Verificacao> verificacoes; // vazio: objetivo só de orientação, sem conferência
};

// Um papel de trabalho disponível num terminal físico deste laboratório.
struct TerminalMissao {
    std::string id;
    std::string usuario;
    std::string papel;
};

struct Manifesto {
    std::string nome;        // o que o jogo manda em abrir_sessao
    std::string laboratorio; // nome do contêiner (th-...)
    std::string usuario;     // quem joga
    std::string host;        // rótulo no prompt
    std::string titulo;
    std::vector<Passo> preparacao;
    std::vector<Objetivo> objetivos;
    std::vector<std::string> dicas; // da mais vaga à mais direta; o jogo mostra uma por vez
    std::vector<TerminalMissao> terminais{}; // vazia: só o CRT, com o usuário padrão
    std::map<std::string, Verificacao> sondas{}; // observações que não contam para a conquista
    bool validacaoEmLote = false;

    // Tem o que conferir: todos os objetivos têm pelo menos uma verificação.
    [[nodiscard]] bool validavel() const noexcept;
};

[[nodiscard]] TerminalMissao perfilTerminal(const Manifesto& manifesto, std::string_view id);

// Lê e valida um manifesto em JSON. Lança ErroManifesto com o motivo.
[[nodiscard]] Manifesto lerManifesto(std::string_view json);

} // namespace th::missao
