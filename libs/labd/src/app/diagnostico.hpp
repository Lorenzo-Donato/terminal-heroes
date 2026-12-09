#pragma once

#include <ostream>

namespace th::app {

// Mostra quais backends estão disponíveis no PATH, sem executá-los.
void diagnosticar(std::ostream& saida, const char* versao);

} // namespace th::app
