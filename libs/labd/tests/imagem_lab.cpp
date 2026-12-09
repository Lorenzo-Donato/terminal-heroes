// Fixture do CTest (imagem_lab): constrói a imagem do laboratório uma vez, antes dos testes com o
// rótulo podman, para que eles rodem em paralelo (ctest -j) sem construir a mesma imagem ao mesmo
// tempo. Sai com 77 (ignorado) sem Podman rootless, como os testes que dependem dela.
#include "podman_teste.hpp"
#include "verificacao.hpp"

#include <cstdlib>
#include <iostream>

int main() {
    th::processo::ExecutorPosix executor;
    if (!th::teste::podmanRootless(executor)) {
        std::cout << "sem Podman rootless: imagem não preparada (integracao_podman confere a recusa)\n";
        return th::teste::ignorado;
    }
    try {
        th::teste::garantirImagem(executor);
        th::teste::conferir(th::laboratorio::imagemExiste(executor, th::teste::imagemLab), "a imagem existe");
    } catch (const std::exception& erro) {
        std::cerr << "erro: " << erro.what() << '\n';
        return EXIT_FAILURE;
    }
    return th::teste::encerrar("imagem_lab");
}
