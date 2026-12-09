#include <cstdlib>
#include <filesystem>
#include <iostream>
#include <string>
#include <string_view>

#ifndef TH_VERSAO
#define TH_VERSAO "0.0.0"
#endif

namespace {

#ifdef _WIN32
constexpr char separadorPath = ';';
constexpr std::string_view extensao = ".exe";
#else
constexpr char separadorPath = ':';
constexpr std::string_view extensao = "";
#endif

// Procura um executável no PATH sem executá-lo.
std::filesystem::path procurarNoPath(std::string_view programa) {
    const char* path = std::getenv("PATH");
    if (path == nullptr) {
        return {};
    }
    const std::string lista{path};
    std::size_t inicio = 0;
    while (inicio <= lista.size()) {
        const std::size_t fim = lista.find(separadorPath, inicio);
        const std::string pasta = lista.substr(inicio, fim == std::string::npos ? std::string::npos : fim - inicio);
        if (!pasta.empty()) {
            std::filesystem::path candidato = std::filesystem::path(pasta) / (std::string(programa) + std::string(extensao));
            std::error_code erro;
            if (std::filesystem::is_regular_file(candidato, erro)) {
                return candidato;
            }
        }
        if (fim == std::string::npos) {
            break;
        }
        inicio = fim + 1;
    }
    return {};
}

int diagnostico() {
    std::cout << "labd " << TH_VERSAO << " — diagnóstico do ambiente\n";
    bool podman = false;
    for (std::string_view programa : {"podman", "qemu-system-x86_64", "qemu-img"}) {
        const std::filesystem::path achado = procurarNoPath(programa);
        std::cout << "  " << programa << ": " << (achado.empty() ? "não encontrado" : achado.string()) << '\n';
        podman = podman || (programa == "podman" && !achado.empty());
    }
    std::cout << (podman ? "Backend de contêiner disponível.\n"
                         : "Instale o Podman para os laboratórios do M1 em diante.\n");
    return EXIT_SUCCESS;
}

void uso() {
    std::cout << "uso: labd --versao | --diagnostico\n";
}

} // namespace

int main(int argc, char** argv) {
    const std::string_view opcao = argc > 1 ? argv[1] : "";
    if (opcao == "--versao") {
        std::cout << "labd " << TH_VERSAO << '\n';
        return EXIT_SUCCESS;
    }
    if (opcao == "--diagnostico") {
        return diagnostico();
    }
    uso();
    return opcao.empty() || opcao == "--ajuda" ? EXIT_SUCCESS : 2;
}
