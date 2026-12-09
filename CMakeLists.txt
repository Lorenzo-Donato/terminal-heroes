cmake_minimum_required(VERSION 3.20)
project(terminal_heroes VERSION 0.2.0 LANGUAGES CXX)

set(CMAKE_CXX_EXTENSIONS OFF)
include(CTest)

add_subdirectory(libs/labd)

# Fitness functions de arquitetura (ADR 0007): camadas, ciclos, shell proibido e limites de complexidade.
find_package(Python3 COMPONENTS Interpreter)
if(BUILD_TESTING AND Python3_FOUND)
    add_test(NAME arquitetura
             COMMAND "${Python3_EXECUTABLE}" "${PROJECT_SOURCE_DIR}/tools/painel/gerar.py" --checar)
    set_tests_properties(arquitetura PROPERTIES SKIP_RETURN_CODE 77 LABELS fitness)
endif()
