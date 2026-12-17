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

static void release_cells(UxbArray *array, int64_t lo, int64_t end) {
    for (int64_t i = 0; i < array->count; ++i) {
        int64_t index = array->lower + i;
        if (index < lo || index >= end)
            free((void *)(uintptr_t)array->data[i]);
    }
}

void uxb_release_text_array(UxbArray *array) {
    release_cells(array, 0, 0);
    free(array->data);
    *array = (UxbArray){0};
}

static void resize_array(UxbArray *array, int64_t lo, int64_t hi, int mode, int text) {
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
    // The overlapping cells now belong to the new block.
    if (text) release_cells(array, lo, mode == 1 ? hi + 1 : lo);
    free(array->data);
    *array = (UxbArray){lo, count, data};
}

void uxb_resize_integer(UxbArray *array, int64_t lo, int64_t hi, int mode) {
    resize_array(array, lo, hi, mode, 0);
}

void uxb_resize_text(UxbArray *array, int64_t lo, int64_t hi, int mode) {
    resize_array(array, lo, hi, mode, 1);
}
