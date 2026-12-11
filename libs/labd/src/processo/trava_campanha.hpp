#pragma once
#include <string_view>

namespace th::processo {
// Trava por campanha, mantida até o processo encerrar (inclusive em falhas).
class TravaCampanha {
public:
    explicit TravaCampanha(std::string_view campanha);
    ~TravaCampanha();
    TravaCampanha(const TravaCampanha&) = delete;
    TravaCampanha& operator=(const TravaCampanha&) = delete;
private:
    int arquivo_ = -1;
};
} // namespace th::processo
