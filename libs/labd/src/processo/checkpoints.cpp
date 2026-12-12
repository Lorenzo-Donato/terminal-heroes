#include "processo/checkpoints.hpp"

#include "nucleo/identificadores.hpp"
#include "processo/posix_comum.hpp"

#include <cerrno>
#include <cstdint>
#include <cstdlib>
#include <filesystem>
#include <fcntl.h>
#include <stdexcept>
#include <sys/stat.h>
#include <unistd.h>

namespace th::processo {
namespace {

namespace fs = std::filesystem;
using detalhe::Descritor;

fs::path pasta() {
    const char* estado = std::getenv("XDG_STATE_HOME");
    if (estado && *estado == '/') {
        return fs::path(estado) / "terminal-heroes-checkpoints";
    }
    const char* casa = std::getenv("HOME");
    if (!casa || *casa != '/') {
        throw std::runtime_error("diretório de estado indisponível / state directory unavailable");
    }
    return fs::path(casa) / ".local/state/terminal-heroes-checkpoints";
}

Descritor abrirPasta(bool criar = false) {
    const auto dir = pasta();
    if (criar) {
        fs::create_directories(dir.parent_path());
        if (::mkdir(dir.c_str(), 0700) < 0 && errno != EEXIST) {
            throw std::runtime_error("não criou diretório de checkpoint / cannot create checkpoint directory");
        }
    }
    Descritor d(::open(dir.c_str(), O_RDONLY | O_CLOEXEC | O_DIRECTORY | O_NOFOLLOW));
    if (!d.aberto() && errno == ENOENT && !criar) {
        return d;
    }
    struct stat info{};
    if (!d.aberto() || ::fstat(d.get(), &info) != 0 || info.st_uid != ::getuid() || (info.st_mode & 0077) != 0) {
        throw std::runtime_error("diretório de checkpoint inseguro / unsafe checkpoint directory");
    }
    return d;
}

std::string nomeDe(std::string_view lab, std::string_view sufixo) {
    if (lab.size() <= 38 || !lab.starts_with("th-c-") || lab[37] != '-' ||
        !nucleo::campanhaValida(lab.substr(5, 32)) || !nucleo::nomeLaboratorioValido(lab)) {
        throw std::invalid_argument("laboratório de checkpoint inválido / invalid checkpoint laboratory");
    }
    return std::string(lab) + std::string(sufixo);
}

void sincronizar(int fd) {
    if (::fsync(fd) < 0) {
        throw std::runtime_error("não sincronizou checkpoint / cannot sync checkpoint");
    }
}

void remover(int pastaFd, const std::string& nome) {
    if (::unlinkat(pastaFd, nome.c_str(), 0) < 0 && errno != ENOENT) {
        throw std::runtime_error("não removeu checkpoint / cannot remove checkpoint");
    }
}

void escrever(int fd, std::string_view dados) {
    while (!dados.empty()) {
        const auto n = ::write(fd, dados.data(), dados.size());
        if (n < 0 && errno == EINTR) { continue; }
        if (n <= 0) { throw std::runtime_error("não gravou checkpoint / cannot write checkpoint"); }
        dados.remove_prefix(static_cast<std::size_t>(n));
    }
}

void publicar(const std::string& nome, std::string_view dados) {
    const auto d = abrirPasta(true);
    const std::string temporario = nome + ".novo";
    remover(d.get(), temporario); // o chamador mantém a trava da campanha
    try {
        const Descritor f(::openat(d.get(), temporario.c_str(), O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0600));
        if (!f.aberto()) { throw std::runtime_error("não abriu checkpoint / cannot open checkpoint"); }
        escrever(f.get(), dados);
        sincronizar(f.get());
        if (::renameat(d.get(), temporario.c_str(), d.get(), nome.c_str()) < 0) {
            throw std::runtime_error("não publicou checkpoint / cannot publish checkpoint");
        }
        sincronizar(d.get());
    } catch (...) {
        ::unlinkat(d.get(), temporario.c_str(), 0);
        throw;
    }
}

bool existe(int dir, const std::string& nome) {
    struct stat info{};
    if (::fstatat(dir, nome.c_str(), &info, AT_SYMLINK_NOFOLLOW) == 0) { return true; }
    if (errno == ENOENT) { return false; }
    throw std::runtime_error("não consultou checkpoint / cannot inspect checkpoint");
}

std::size_t tamanhoCheckpoint(int fd) {
    struct stat info{};
    if (fd < 0 || ::fstat(fd, &info) != 0 || !S_ISREG(info.st_mode) || info.st_uid != ::getuid() ||
        info.st_nlink != 1 || (info.st_mode & 0077) != 0 || info.st_size <= 0 ||
        static_cast<std::uintmax_t>(info.st_size) > limiteCheckpoint) {
        throw std::runtime_error("checkpoint inválido / invalid checkpoint");
    }
    return static_cast<std::size_t>(info.st_size);
}

void marcar(const std::string& nome, bool pendente) {
    if (pendente) {
        publicar(nome, "1");
    } else if (const auto d = abrirPasta(); d.aberto()) {
        remover(d.get(), nome);
        sincronizar(d.get());
    }
}

bool marcado(const std::string& nome) {
    const auto d = abrirPasta();
    return d.aberto() && existe(d.get(), nome);
}

} // namespace

std::optional<std::string> lerCheckpoint(std::string_view laboratorio) {
    const auto nome = nomeDe(laboratorio, ".tar");
    const auto d = abrirPasta();
    if (!d.aberto()) { return {}; }
    const Descritor f(::openat(d.get(), nome.c_str(), O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK));
    if (!f.aberto() && errno == ENOENT) { return {}; }
    std::string dados(tamanhoCheckpoint(f.get()), '\0');
    std::size_t lido = 0;
    while (lido < dados.size()) {
        const auto n = ::read(f.get(), dados.data() + lido, dados.size() - lido);
        if (n < 0 && errno == EINTR) { continue; }
        if (n <= 0) { throw std::runtime_error("checkpoint incompleto / truncated checkpoint"); }
        lido += static_cast<std::size_t>(n);
    }
    return dados;
}

void gravarCheckpoint(std::string_view laboratorio, std::string_view dados) {
    if (dados.empty() || dados.size() > limiteCheckpoint) {
        throw std::runtime_error("checkpoint fora do limite / checkpoint size out of bounds");
    }
    publicar(nomeDe(laboratorio, ".tar"), dados);
}

bool restauracaoPendente(std::string_view laboratorio) {
    return marcado(nomeDe(laboratorio, ".restaurando"));
}

void marcarRestauracao(std::string_view laboratorio, bool pendente) {
    marcar(nomeDe(laboratorio, ".restaurando"), pendente);
}

bool reinicioPendente(std::string_view laboratorio) {
    return marcado(nomeDe(laboratorio, ".reiniciando"));
}

void marcarReinicio(std::string_view laboratorio, bool pendente) {
    marcar(nomeDe(laboratorio, ".reiniciando"), pendente);
}

void apagarCheckpoint(std::string_view laboratorio) {
    const auto nome = nomeDe(laboratorio, ".tar");
    if (const auto d = abrirPasta(); d.aberto()) {
        remover(d.get(), nome);
        remover(d.get(), nomeDe(laboratorio, ".restaurando"));
        remover(d.get(), nome + ".novo");
        remover(d.get(), nomeDe(laboratorio, ".restaurando.novo"));
        sincronizar(d.get());
    }
}

void apagarCheckpointsDaCampanha(std::string_view campanha) {
    if (!nucleo::campanhaValida(campanha)) {
        throw std::invalid_argument("campanha inválida / invalid campaign ID");
    }
    const auto d = abrirPasta();
    if (!d.aberto()) { return; }
    const auto prefixo = "th-c-" + std::string(campanha) + "-";
    for (const auto& item : fs::directory_iterator(pasta())) {
        const auto nome = item.path().filename().string();
        if (nome.starts_with(prefixo) && (nome.ends_with(".tar") || nome.ends_with(".restaurando") ||
            nome.ends_with(".reiniciando") || nome.ends_with(".tar.novo") ||
            nome.ends_with(".restaurando.novo") || nome.ends_with(".reiniciando.novo"))) {
            remover(d.get(), nome);
        }
    }
    sincronizar(d.get());
}

} // namespace th::processo
