# labd: laboratório Linux, sessões de terminal e validação (ADR 0002 e 0007).
# Camadas em um só sentido, vigiadas pelo teste "arquitetura":
#   nucleo (vocabulário e portas) <- processo (adaptador POSIX) e laboratorio (backends) <- app (labd)

include(FetchContent)

add_library(labd_cpp INTERFACE)
target_compile_features(labd_cpp INTERFACE cxx_std_20)
target_include_directories(labd_cpp INTERFACE src)
if(MSVC)
    target_compile_options(labd_cpp INTERFACE /W4 /utf-8)
else()
    target_compile_options(labd_cpp INTERFACE -Wall -Wextra -Wpedantic -Wconversion -Wshadow)
endif()

add_library(nucleo STATIC src/nucleo/identificadores.cpp)
target_link_libraries(nucleo PUBLIC labd_cpp)

add_library(laboratorio STATIC src/laboratorio/comando_podman.cpp src/laboratorio/laboratorio_podman.cpp)
target_link_libraries(laboratorio PUBLIC nucleo)

add_library(sessao STATIC src/sessao/sessao_terminal.cpp src/sessao/historico.cpp)
target_link_libraries(sessao PUBLIC nucleo)

# Emulador de terminal (ADR 0003). A libghostty-vt é compilada pelo Zig 0.17, então fica atrás
# de uma opção: o CI liga, e quem não tem o Zig ainda compila e testa todo o resto.
# Labd portátil (release, ADR 0012): libghostty-vt, libstdc++ e libgcc embutidas no executável, que
# então só depende da libc e roda em qualquer Linux x86-64 recente, inclusive no WSL.
option(TH_LABD_PORTATIL "Labd sem bibliotecas compartilhadas além da libc (para o release)" OFF)
option(TH_GHOSTTY "Compila o adaptador da libghostty-vt (precisa do zig 0.17 no PATH)" OFF)
set(TH_GHOSTTY_COMMIT 57f843b352563043c9bce45a9c44b12c59f4d902 CACHE STRING "Commit fixado da Ghostty")
# CPU genérica (baseline) em vez da CPU da máquina: o labd roda em qualquer x86-64/arm64 e o cache do
# Zig vale entre máquinas diferentes (os runners do CI mudam de CPU, e com "native" ele recompilava tudo).
set(GHOSTTY_ZIG_BUILD_FLAGS "-Dcpu=baseline" CACHE STRING "Opções extras do zig build da libghostty-vt")
if(TH_GHOSTTY)
    FetchContent_Declare(ghostty
        GIT_REPOSITORY https://github.com/ghostty-org/ghostty.git
        GIT_TAG ${TH_GHOSTTY_COMMIT})
    FetchContent_MakeAvailable(ghostty)
    add_library(vt STATIC src/vt/emulador_ghostty.cpp)
    if(TH_LABD_PORTATIL)
        target_link_libraries(vt PUBLIC nucleo PRIVATE ghostty-vt-static)
    else()
        target_link_libraries(vt PUBLIC nucleo PRIVATE ghostty-vt)
    endif()
endif()

FetchContent_Declare(nlohmann_json
    GIT_REPOSITORY https://github.com/nlohmann/json.git
    GIT_TAG v3.12.0
    GIT_SHALLOW TRUE)
FetchContent_MakeAvailable(nlohmann_json)

add_library(protocolo STATIC src/protocolo/teclas.cpp src/protocolo/mensagens.cpp src/protocolo/servidor.cpp)
# O servidor valida as missões numa thread à parte (std::async).
find_package(Threads REQUIRED)
target_link_libraries(protocolo PUBLIC nucleo sessao Threads::Threads PRIVATE nlohmann_json::nlohmann_json)

# Missões (ADR 0006): manifesto, preparação e validação por acesso efetivo.
add_library(missao STATIC src/missao/manifesto.cpp src/missao/validador.cpp)
target_link_libraries(missao PUBLIC nucleo laboratorio PRIVATE nlohmann_json::nlohmann_json)

# Os manifestos de content/missions são embutidos no labd: nada de procurar arquivos em tempo de
# execução (o labd roda no Linux, no WSL ou num contêiner, cada um com seus caminhos).
file(GLOB TH_MANIFESTOS CONFIGURE_DEPENDS "${PROJECT_SOURCE_DIR}/content/missions/*.json")
list(SORT TH_MANIFESTOS)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${TH_MANIFESTOS})
set(TH_EMBUTIDOS "")
foreach(manifesto IN LISTS TH_MANIFESTOS)
    file(READ "${manifesto}" conteudo)
    string(APPEND TH_EMBUTIDOS "    R\"THMISSAO(${conteudo})THMISSAO\",\n")
endforeach()
list(LENGTH TH_MANIFESTOS TH_QUANTOS)
file(CONFIGURE OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/gerado/missoes_embutidas.hpp" CONTENT
"#pragma once
// Gerado pelo CMake a partir de content/missions/*.json. Não edite.
#include <array>
#include <string_view>
namespace th::app {
inline constexpr std::array<std::string_view, ${TH_QUANTOS}> manifestosEmbutidos{
${TH_EMBUTIDOS}};
} // namespace th::app
" @ONLY)
add_library(missoes_embutidas INTERFACE)
target_include_directories(missoes_embutidas INTERFACE "${CMAKE_CURRENT_BINARY_DIR}/gerado")

add_library(app_cli STATIC src/app/cli.cpp src/app/diagnostico.cpp)
target_link_libraries(app_cli PUBLIC nucleo)

set(TH_POSIX OFF)
if(UNIX)
    set(TH_POSIX ON)
    add_library(processo STATIC src/processo/posix_comum.cpp src/processo/executor_posix.cpp
        src/processo/pty_posix.cpp src/processo/terminal_local.cpp src/processo/linhas_stdio.cpp src/processo/trava_campanha.cpp
        src/processo/checkpoints.cpp src/processo/ambiente.cpp)
    target_link_libraries(processo PUBLIC nucleo)

    add_executable(labd src/app/main.cpp src/app/missoes.cpp)
    target_link_libraries(labd PRIVATE app_cli laboratorio missao missoes_embutidas processo protocolo sessao)
    if(TH_GHOSTTY)
        target_link_libraries(labd PRIVATE vt)
        target_compile_definitions(labd PRIVATE TH_COM_GHOSTTY)
    endif()
    target_compile_definitions(labd PRIVATE TH_VERSAO="${PROJECT_VERSION}")
    if(TH_LABD_PORTATIL)
        target_link_options(labd PRIVATE -static-libstdc++ -static-libgcc)
    endif()
else()
    message(STATUS "labd: o executável e o adaptador de processos exigem POSIX nesta versão (Windows no M6).")
endif()

if(BUILD_TESTING)
    function(th_teste nome)
        add_executable(teste_${nome} tests/${nome}.cpp)
        target_link_libraries(teste_${nome} PRIVATE ${ARGN})
        target_include_directories(teste_${nome} PRIVATE tests)
        add_test(NAME ${nome} COMMAND teste_${nome})
        set_tests_properties(${nome} PROPERTIES SKIP_RETURN_CODE 77 LABELS unidade)
    endfunction()

    th_teste(comando_podman laboratorio)
    th_teste(laboratorio_podman laboratorio)
    th_teste(cli app_cli)
    th_teste(sessao_terminal sessao)
    th_teste(protocolo protocolo)

    # Exercitado em conjunto com a Godot pelo workflow de testes.
    add_executable(teste_contrato_protocolo tests/contrato_protocolo.cpp)
    target_link_libraries(teste_contrato_protocolo PRIVATE protocolo)

    th_teste(missao missao)
    target_compile_definitions(teste_missao PRIVATE TH_PASTA_MISSOES="${PROJECT_SOURCE_DIR}/content/missions")

    if(TH_GHOSTTY)
        th_teste(emulador_ghostty vt)
    endif()

    if(TH_POSIX)
        th_teste(executor_posix processo)
        set_tests_properties(executor_posix PROPERTIES LABELS integracao)

        th_teste(pty_posix processo)
        set_tests_properties(pty_posix PROPERTIES LABELS integracao TIMEOUT 120)

        if(TH_GHOSTTY)
            th_teste(sessao_ghostty processo sessao vt)
            set_tests_properties(sessao_ghostty PROPERTIES LABELS integracao TIMEOUT 120)
        endif()

        # Fixture: a imagem do laboratório é construída uma vez, antes dos testes com o rótulo podman,
        # que então rodam em paralelo (ctest -j) sem disputar o mesmo build.
        th_teste(imagem_lab laboratorio processo)
        target_compile_definitions(teste_imagem_lab PRIVATE
            TH_CONTEXTO_IMAGEM="${PROJECT_SOURCE_DIR}/environments/lab-debian")
        set_tests_properties(imagem_lab PROPERTIES LABELS "integracao;podman" TIMEOUT 900 FIXTURES_SETUP imagem_lab)

        th_teste(integracao_podman laboratorio processo)
        if(TH_GHOSTTY)
            target_link_libraries(teste_integracao_podman PRIVATE sessao vt)
            target_compile_definitions(teste_integracao_podman PRIVATE TH_COM_GHOSTTY)
        endif()
        target_compile_definitions(teste_integracao_podman PRIVATE
            TH_CONTEXTO_IMAGEM="${PROJECT_SOURCE_DIR}/environments/lab-debian")
        set_tests_properties(integracao_podman PROPERTIES LABELS "integracao;podman" TIMEOUT 900
                             FIXTURES_REQUIRED imagem_lab)

        # Testes de abuso (Ciclo A): cargas finitas dentro de um laboratório descartável.
        th_teste(integracao_seguranca laboratorio processo)
        target_compile_definitions(teste_integracao_seguranca PRIVATE
            TH_CONTEXTO_IMAGEM="${PROJECT_SOURCE_DIR}/environments/lab-debian")
        set_tests_properties(integracao_seguranca PROPERTIES LABELS "integracao;podman" TIMEOUT 600
                             FIXTURES_REQUIRED imagem_lab)

        # Uma entrada por missão, cada uma no seu contêiner, para o ctest -j rodá-las em paralelo.
        # O executável sem argumento ainda roda todas (útil para depurar fora do CTest).
        # Uma missão validável sem casos no teste falha: toda missão nova chega com testes adversariais.
        add_executable(teste_integracao_missao tests/integracao_missao.cpp)
        target_link_libraries(teste_integracao_missao PRIVATE laboratorio missao processo)
        target_include_directories(teste_integracao_missao PRIVATE tests)
        target_compile_definitions(teste_integracao_missao PRIVATE
            TH_CONTEXTO_IMAGEM="${PROJECT_SOURCE_DIR}/environments/lab-debian"
            TH_PASTA_MISSOES="${PROJECT_SOURCE_DIR}/content/missions")
        foreach(manifesto IN LISTS TH_MANIFESTOS)
            get_filename_component(missao "${manifesto}" NAME_WE)
            add_test(NAME integracao_missao_${missao} COMMAND teste_integracao_missao ${missao})
            set_tests_properties(integracao_missao_${missao} PROPERTIES LABELS "integracao;podman" TIMEOUT 600
                                 SKIP_RETURN_CODE 77 FIXTURES_REQUIRED imagem_lab)
        endforeach()

        add_test(NAME labd_versao COMMAND labd --versao)
        set_tests_properties(labd_versao PROPERTIES PASS_REGULAR_EXPRESSION "^labd ${PROJECT_VERSION}" LABELS fumaca)
        add_test(NAME labd_diagnostico COMMAND labd --diagnostico)
        set_tests_properties(labd_diagnostico PROPERTIES LABELS fumaca)
        add_test(NAME labd_opcao_invalida COMMAND labd --nao-existe)
        set_tests_properties(labd_opcao_invalida PROPERTIES WILL_FAIL TRUE LABELS fumaca)
    endif()
endif()
