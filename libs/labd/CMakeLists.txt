# labd: laboratório Linux, sessões de terminal e validação (ADR 0002).
# Camadas em um só sentido: nucleo -> laboratorio -> labd.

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

add_library(laboratorio STATIC src/laboratorio/comando_podman.cpp)
target_link_libraries(laboratorio PUBLIC nucleo)

add_executable(labd src/app/main.cpp)
target_link_libraries(labd PRIVATE labd_cpp)
target_compile_definitions(labd PRIVATE TH_VERSAO="${PROJECT_VERSION}")

if(BUILD_TESTING)
    add_executable(teste_laboratorio tests/laboratorio.cpp)
    target_link_libraries(teste_laboratorio PRIVATE laboratorio)
    add_test(NAME laboratorio COMMAND teste_laboratorio)

    add_test(NAME labd_versao COMMAND labd --versao)
    set_tests_properties(labd_versao PROPERTIES PASS_REGULAR_EXPRESSION "^labd ${PROJECT_VERSION}")
    add_test(NAME labd_diagnostico COMMAND labd --diagnostico)
    add_test(NAME labd_opcao_invalida COMMAND labd --nao-existe)
    set_tests_properties(labd_opcao_invalida PROPERTIES WILL_FAIL TRUE)
endif()
