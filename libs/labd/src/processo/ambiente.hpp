#pragma once

#include <string>
#include <string_view>

namespace th::processo {

// O PATH sem as pastas dos discos do Windows que o WSL acrescenta (/mnt/c/..., /mnt/d/...).
// Cada `podman` procura vários runtimes OCI ausentes em todas as pastas do PATH; no WSL, cada busca
// numa pasta /mnt/<letra> atravessa o 9p e custa dezenas de milissegundos. Com elas, um podman levava
// ~0,8 s; sem elas, ~0,05 s. O labd nunca executa programas do Windows, então nada se perde.
std::string pathSemDiscosDoWindows(std::string_view path);

// Aplica pathSemDiscosDoWindows ao PATH do processo. Chamar no início do main, antes de criar threads.
void limparPathDoWindows();

} // namespace th::processo
