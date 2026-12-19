#include <float.h>
#include <quadmath.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

_Static_assert(LDBL_MANT_DIG == 64 && FLT128_MANT_DIG == 113,
               "Linux x86-64 extended formats required");

/* Scalar tags 1..3 match ElfBigSource. Wide operands are addresses. */
static __float128 operand(uint64_t bits, int tag) {
    double d;
    switch (tag) {
    case 0: return 0;
    case 1: return (int64_t)bits;
    case 2: return bits;
    case 3: memcpy(&d, &bits, sizeof d); return d;
    case 80: return *(const long double *)(uintptr_t)bits;
    case 128: return *(const __float128 *)(uintptr_t)bits;
    default: abort();
    }
}

/* Operations 1..4 follow UXBBigOperation. Round in the target format. */
#define EVAL(N, TYPE) \
void uxb_extended_eval##N(TYPE *out, int op, uint64_t a, uint64_t b, int ak, int bk) { \
    TYPE x = operand(a, ak), y = operand(b, bk); \
    switch (op) { \
    case -1: *out = -x; break; \
    case 0: *out = x; break; \
    case 1: *out = x + y; break; \
    case 2: *out = x - y; break; \
    case 3: *out = x * y; break; \
    case 4: *out = x / y; break; \
    default: abort(); \
    } \
}
EVAL(80, long double)
EVAL(128, __float128)

void uxb_extended_eval64(double *out, int op, uint64_t a, uint64_t b, int ak, int bk) {
    __float128 value;
    uxb_extended_eval128(&value, op, a, b, ak, bk);
    *out = (double)value;
}

int uxb_extended_print80(const long double *x) {
    return printf("%.21Lg", *x);
}

int uxb_extended_print128(const __float128 *x) {
    char text[96];
    int n = quadmath_snprintf(text, sizeof text, "%.36Qg", *x);
    if (n < 0 || (size_t)n >= sizeof text) abort();
    return printf("%s", text);
}
