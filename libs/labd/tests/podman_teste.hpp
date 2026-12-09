#pragma once

// Apoio dos testes contra Podman real: Podman rootless presente e imagem do laboratório pronta.
// O CTest prepara a imagem uma vez, na fixture imagem_lab, antes dos testes com o rótulo podman, que
// então rodam em paralelo sem disputar o build. Quem roda um teste direto (sem o CTest) ainda tem a
// imagem construída na primeira vez.
#include "laboratorio/laboratorio_podman.hpp"
#include "processo/executor_posix.hpp"

#include <chrono>
#include <iostream>
#include <string>

#ifndef TH_CONTEXTO_IMAGEM
#error "TH_CONTEXTO_IMAGEM precisa apontar para environments/lab-debian"
#endif

namespace th::teste {

inline const std::string imagemLab{th::laboratorio::imagemPadrao};

// Podman instalado, rootless e sem mapear o root do contêiner no root do host (ADR 0004).
inline bool podmanRootless(th::processo::ExecutorPosix& executor) {
    using namespace std::chrono_literals;
    th::nucleo::PedidoProcesso pedido;
    pedido.argumentos = th::laboratorio::argumentosAmbiente();
    pedido.prazo = 30s;
    const th::nucleo::ResultadoProcesso ambiente = executor.executar(pedido);
    return ambiente.sucesso() && th::laboratorio::rootlessConfirmado(ambiente.saida);
}

inline void garantirImagem(th::nucleo::ExecutorDeProcessos& executor) {
    if (!th::laboratorio::imagemExiste(executor, imagemLab)) {
        std::cout << "construindo " << imagemLab << " (só na primeira vez)\n";
        th::laboratorio::construirImagem(executor, imagemLab, TH_CONTEXTO_IMAGEM);
    }
}

} // namespace th::teste
