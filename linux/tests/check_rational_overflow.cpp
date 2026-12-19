#include <stdint.h>
#include "../../native/uxb_runtime/uxb_runtime.h"

enum {
#define UXB_RAT(sym, id, spelling) rat_##sym = id,
#include "../../src/mir/mir_rational_catalog.bi"
#undef UXB_RAT
};

int main(void) {
    int64_t big = __uxb_rt_rational(rat_FROM_I64, INT64_MAX, 0);
    int64_t square = __uxb_rt_rational(rat_MUL, big, big);
    if (!square) return 2;
    __uxb_rt_rational(rat_MUL, square, big);
    return 3;
}
