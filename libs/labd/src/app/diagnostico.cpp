#include "app/diagnostico.hpp"

#include "laboratorio/comando_podman.hpp"

#include <cstdlib>
#include <filesystem>
#include <string>
#include <string_view>

namespace th::app {
namespace {

#ifdef _WIN32
constexpr char separadorPath = ';';
constexpr std::string_view extensao = ".exe";
#else
constexpr char separadorPath = ':';
constexpr std::string_view extensao = "";
#endif

std::filesystem::path procurarEm(const std::string& pasta, std::string_view programa) {
    if (pasta.empty()) {
        return {};
    }
    std::filesystem::path candidato = std::filesystem::path(pasta) / (std::string(programa) + std::string(extensao));
    std::error_code erro;
    return std::filesystem::is_regular_file(candidato, erro) ? candidato : std::filesystem::path{};
}

// Procura um executável no PATH sem executá-lo.
std::filesystem::path procurarNoPath(std::string_view programa) {
    const char* path = std::getenv("PATH");
    const std::string lista = path == nullptr ? "" : path;
    std::size_t inicio = 0;
    while (inicio < lista.size()) {
        std::size_t fim = lista.find(separadorPath, inicio);
        fim = fim == std::string::npos ? lista.size() : fim;
        std::filesystem::path achado = procurarEm(lista.substr(inicio, fim - inicio), programa);
        if (!achado.empty()) {
            return achado;
        }
        inicio = fim + 1;
    }
    return {};
}

} // namespace

void diagnosticar(std::ostream& saida, const char* versao) {
    saida << "labd " << versao << " — diagnóstico do ambiente\n";
    bool podman = false;
    for (std::string_view programa : {laboratorio::programaPodman, std::string_view("qemu-system-x86_64"), std::string_view("qemu-img")}) {
        const std::filesystem::path achado = procurarNoPath(programa);
        saida << "  " << programa << ": " << (achado.empty() ? "não encontrado" : achado.string()) << '\n';
        podman = podman || (programa == laboratorio::programaPodman && !achado.empty());
    }
    saida << (podman ? "Backend de contêiner disponível.\n" : "Instale o Podman para usar os laboratórios.\n");
}

} // namespace th::app
