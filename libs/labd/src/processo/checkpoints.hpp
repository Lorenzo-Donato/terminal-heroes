#pragma once

#include <optional>
#include <string>
#include <string_view>

namespace th::processo {

// Dados opacos do laboratório. Somente o contêiner interpreta o arquivo tar.
inline constexpr std::size_t limiteCheckpoint = 32 * 1024 * 1024;

[[nodiscard]] std::optional<std::string> lerCheckpoint(std::string_view laboratorio);
void gravarCheckpoint(std::string_view laboratorio, std::string_view dados);
[[nodiscard]] bool restauracaoPendente(std::string_view laboratorio);
void marcarRestauracao(std::string_view laboratorio, bool pendente);
[[nodiscard]] bool reinicioPendente(std::string_view laboratorio);
void marcarReinicio(std::string_view laboratorio, bool pendente);
void apagarCheckpoint(std::string_view laboratorio);
void apagarCheckpointsDaCampanha(std::string_view campanha);

} // namespace th::processo
