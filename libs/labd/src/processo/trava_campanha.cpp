#include "processo/trava_campanha.hpp"
#include "nucleo/identificadores.hpp"
#include <fcntl.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>
#include <stdexcept>
#include <string>

namespace th::processo {
TravaCampanha::TravaCampanha(std::string_view campanha) {
    if (campanha.empty()) { return; } // ferramenta legada, fora dos slots
    if (!nucleo::campanhaValida(campanha)) {
        throw std::invalid_argument("campanha inválida / invalid campaign ID");
    }
    const std::string pasta = "/tmp/terminal-heroes-lock-" + std::to_string(::getuid());
    ::mkdir(pasta.c_str(), 0700);
    struct stat info{};
    if (::lstat(pasta.c_str(), &info) != 0 || !S_ISDIR(info.st_mode) ||
        info.st_uid != ::getuid() || (info.st_mode & 0077) != 0) {
        throw std::runtime_error("diretório de trava inseguro / unsafe lock directory");
    }
    const auto caminho = pasta + "/" + std::string(campanha);
    const int arquivo = ::open(caminho.c_str(), O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0600);
    if (arquivo < 0) {
        throw std::runtime_error("não abriu a trava / cannot open campaign lock");
    }
    if (::fstat(arquivo, &info) != 0 || !S_ISREG(info.st_mode) || info.st_uid != ::getuid() ||
        info.st_nlink != 1 || ::flock(arquivo, LOCK_EX | LOCK_NB) != 0) {
        ::close(arquivo);
        throw std::runtime_error("campanha ocupada ou trava insegura / campaign busy or unsafe lock");
    }
    arquivo_ = arquivo;
}

TravaCampanha::~TravaCampanha() {
    if (arquivo_ >= 0) { ::close(arquivo_); }
    // Nunca apaga a trava: outra instância pode já estar esperando neste inode.
}
} // namespace th::processo
