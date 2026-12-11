#pragma once

#include <string_view>

// Validação de identificadores que viram argumentos de processos (ADR 0005).
// Só biblioteca padrão: esta camada é a base de todas as outras.
namespace th::nucleo {

// Nome de laboratório: "th-" seguido de 1 a 40 caracteres [a-z0-9-], sem hífen no início.
bool nomeLaboratorioValido(std::string_view nome) noexcept;
bool campanhaValida(std::string_view campanha) noexcept;

// Usuário Linux dentro do laboratório: [a-z_][a-z0-9_-]{0,31}.
bool usuarioValido(std::string_view usuario) noexcept;

// Nome de host exibido no prompt (penguin@antarctica): rótulo DNS [a-z0-9-]{1,63},
// sem hífen no início nem no fim.
bool hostValido(std::string_view host) noexcept;

// Referência de imagem: [a-z0-9./:_@-], até 200 caracteres, sem começar por '-' ou '/'.
bool imagemValida(std::string_view imagem) noexcept;

} // namespace th::nucleo
