// Private System V ABI shared with elf64_arrays.fbs.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    int64_t lower, count;
    int64_t *data;
} UxbArray;

static void fail(const char *message) {
    fprintf(stderr, "%s\n", message);
    exit(1);
}

void uxb_resize_integer(UxbArray *array, int64_t lo, int64_t hi, int mode) {
    // mode 2 represents DIM a(), the only permitted empty declaration.
    if (!array || lo < INT32_MIN || lo > INT32_MAX ||
        hi < INT32_MIN || hi > INT32_MAX ||
        (mode == 2 ? (lo != 0 || hi != -1) : hi < lo))
        fail("REDIM: invalid array bounds");

    int64_t count = hi - lo + 1;
    int64_t *data = count ? calloc((size_t)count, sizeof(*data)) : NULL;
    if (count && !data) fail("REDIM: allocation failed");
    if (mode == 1 && array->count) {
        int64_t old_end = array->lower + array->count;
        int64_t start = lo > array->lower ? lo : array->lower;
        int64_t end = hi + 1 < old_end ? hi + 1 : old_end;
        if (start < end)
            memcpy(data + (start - lo), array->data + (start - array->lower),
                   (size_t)(end - start) * sizeof(*data));
    }
    free(array->data);
    *array = (UxbArray){lo, count, data};
}
