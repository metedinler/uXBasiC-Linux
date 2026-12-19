#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../runtime_ext/bigfp/uxb_bigi_gmp.h"

typedef struct { uint64_t length; unsigned char bytes[]; } Text;
extern Text *uxb_text_from_bytes(const char *, size_t);

static _Noreturn void big_error(const char *msg) {
    fprintf(stderr, "%s\n", msg);
    exit(1);
}

// Never format a borrowed big pointer. Its identity carries the GMP/MPFR value.
static const char *source(uint64_t bits, int type, char buf[64]) {
    switch (type) {
    case 0: return bits ? (const char *)(uintptr_t)bits : "0";
    case 1: snprintf(buf, 64, "%lld", (long long)bits); break;
    case 2: snprintf(buf, 64, "%llu", (unsigned long long)bits); break;
    case 3: {
        double value;
        memcpy(&value, &bits, sizeof value);
        snprintf(buf, 64, "%.17g", value);
        break;
    }
    case 4: {
        const Text *s = (const Text *)(uintptr_t)bits;
        if (!s || memchr(s->bytes, 0, s->length)) big_error("invalid BIGINIT text");
        return (const char *)s->bytes;
    }
    default: big_error("invalid big number operand");
    }
    return buf;
}

static const char *checked(const char *value, int status) {
    if (status == 1) big_error("BALL division by zero: divisor interval contains zero");
    if (status == 2) big_error("BALL output buffer too small");
    if (!value || status) big_error("big number operation failed");
    return value;
}

const char *uxb_big_init(const char *kind, uint64_t bits, int type, int precision) {
    char buf[64];
    int status = 0;
    const char *v = __uxb_rt_big_native_init_checked(kind, source(bits, type, buf), precision, &status);
    return checked(v, status);
}

uintptr_t uxb_big_binary(const char *kind, int op, uint64_t x, uint64_t y, int a, int b) {
    char left[64], right[64];
    const char *lhs = source(x, a, left), *rhs = source(y, b, right);
    if (!op) return (uintptr_t)(intptr_t)__uxb_rt_big_native_cmp(kind, lhs, rhs, 0);
    int status = 0;
    const char *v = __uxb_rt_big_native_binop_checked(kind, op, lhs, rhs, &status);
    return (uintptr_t)checked(v, status);
}

int uxb_big_print(const char *value) { return printf("%s", value ? value : "0"); }
Text *uxb_big_string(const char *value) {
    if (!value) value = "0";
    return uxb_text_from_bytes(value, strlen(value));
}
