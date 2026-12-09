# labd: laboratório Linux, sessões de terminal e validação (ADR 0002 e 0007).
# Camadas em um só sentido, vigiadas pelo teste "arquitetura":
#   nucleo (vocabulário e portas) <- processo (adaptador POSIX) e laboratorio (backends) <- app (labd)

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

add_library(app_cli STATIC src/app/cli.cpp src/app/diagnostico.cpp)
target_link_libraries(app_cli PUBLIC labd_cpp)

set(TH_POSIX OFF)
if(UNIX)
    set(TH_POSIX ON)
    add_library(processo STATIC src/processo/posix_comum.cpp src/processo/executor_posix.cpp
        src/processo/pty_posix.cpp src/processo/terminal_local.cpp)
    target_link_libraries(processo PUBLIC nucleo)

    add_executable(labd src/app/main.cpp)
    target_link_libraries(labd PRIVATE app_cli laboratorio processo)
    target_compile_definitions(labd PRIVATE TH_VERSAO="${PROJECT_VERSION}")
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

    if(TH_POSIX)
        th_teste(executor_posix processo)
        set_tests_properties(executor_posix PROPERTIES LABELS integracao)

        th_teste(pty_posix processo)
        set_tests_properties(pty_posix PROPERTIES LABELS integracao TIMEOUT 120)

        th_teste(integracao_podman laboratorio processo)
        target_compile_definitions(teste_integracao_podman PRIVATE
            TH_CONTEXTO_IMAGEM="${PROJECT_SOURCE_DIR}/environments/lab-debian")
        set_tests_properties(integracao_podman PROPERTIES LABELS "integracao;podman" TIMEOUT 900)

        add_test(NAME labd_versao COMMAND labd --versao)
        set_tests_properties(labd_versao PROPERTIES PASS_REGULAR_EXPRESSION "^labd ${PROJECT_VERSION}" LABELS fumaca)
        add_test(NAME labd_diagnostico COMMAND labd --diagnostico)
        set_tests_properties(labd_diagnostico PROPERTIES LABELS fumaca)
        add_test(NAME labd_opcao_invalida COMMAND labd --nao-existe)
        set_tests_properties(labd_opcao_invalida PROPERTIES WILL_FAIL TRUE LABELS fumaca)
    endif()
endif()
