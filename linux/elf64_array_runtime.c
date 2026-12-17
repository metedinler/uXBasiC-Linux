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

static void resize_array(UxbArray *array, int64_t lo, int64_t hi, int mode, int text, size_t stride) {
    // mode 2 represents DIM a(), the only permitted empty declaration.
    if (!array || lo < INT32_MIN || lo > INT32_MAX ||
        hi < INT32_MIN || hi > INT32_MAX ||
        (mode == 2 ? (lo != 0 || hi != -1) : hi < lo))
        fail("REDIM: invalid array bounds");

    int64_t count = hi - lo + 1;
    int64_t *data = count ? calloc((size_t)count, stride) : NULL;
    if (count && !data) fail("REDIM: allocation failed");
    if (mode == 1 && array->count) {
        int64_t old_end = array->lower + array->count;
        int64_t start = lo > array->lower ? lo : array->lower;
        int64_t end = hi + 1 < old_end ? hi + 1 : old_end;
        if (start < end)
            memcpy((char *)data + (start - lo) * stride,
                   (char *)array->data + (start - array->lower) * stride,
                   (size_t)(end - start) * stride);
    }
    // The overlapping cells now belong to the new block.
    if (text) release_cells(array, lo, mode == 1 ? hi + 1 : lo);
    free(array->data);
    *array = (UxbArray){lo, count, data};
}

void uxb_resize_integer(UxbArray *array, int64_t lo, int64_t hi, int mode) {
    resize_array(array, lo, hi, mode, 0, sizeof(int64_t));
}

void uxb_resize_text(UxbArray *array, int64_t lo, int64_t hi, int mode) {
    resize_array(array, lo, hi, mode, 1, sizeof(int64_t));
}

void uxb_resize_record(UxbArray *array, int64_t lo, int64_t hi, int mode, size_t stride) {
    if (!stride) fail("invalid record size");
    resize_array(array, lo, hi, mode, 0, stride);
}

#ifdef UXB_ELF_EACH
extern void *uxb_each_text_copy(const void *source);

// Six stack words per EACH. The owner descriptor survives REDIM.
typedef struct {
    UxbArray *owner;
    char *copy;
    int64_t count, position;
    size_t stride;
    int64_t text;
} UxbEach;
_Static_assert(sizeof(UxbEach) == 48, "ELF64 EACH frame size");

void uxb_each_close(UxbEach *it) {
    if (it->copy && it->text) {
        int64_t *cells = (int64_t *)it->copy;
        for (int64_t i = 0; i < it->count; ++i) free((void *)(uintptr_t)cells[i]);
    }
    free(it->copy);
    *it = (UxbEach){0};
}

UxbEach *uxb_each_open(UxbEach *it, UxbArray *array, size_t stride, int snapshot, int text) {
    uxb_each_close(it);
    if (!array || !stride || (uint64_t)array->count > SIZE_MAX / stride)
        fail("invalid EACH array");
    it->text = text;
    it->stride = stride;
    it->count = array->count;
    if (!snapshot) it->owner = array;
    else if (it->count) {
        size_t bytes = it->count * stride;
        it->copy = malloc(bytes);
        if (!it->copy) fail("EACH: allocation failed");
        if (text) {
            int64_t *cells = (int64_t *)it->copy;
            for (int64_t i = 0; i < it->count; ++i)
                cells[i] = (intptr_t)uxb_each_text_copy((void *)(uintptr_t)array->data[i]);
        } else memcpy(it->copy, array->data, bytes);
    }
    return it;
}

void *uxb_each_next(UxbEach *it) {
    if (it->position >= it->count) return NULL;
    char *base = it->copy;
    if (it->owner) {
        if (it->position >= it->owner->count) fail("array index out of bounds");
        base = (char *)it->owner->data;
    }
    return base + it->position++ * it->stride;
}
#endif
