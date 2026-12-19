// Linux x86-64 VIRTUAL byte space. Reserve a contiguous span so even an
// unaligned source operation crossing the RAM/file boundary stays atomic
// with respect to bounds validation.
#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
#include <fcntl.h>

typedef struct {
    uint64_t length;
    unsigned char bytes[];
} Text;
extern Text *uxb_text_from_bytes(const char *, size_t);

static unsigned char *mapping, *base;
static size_t reserved, capacity;

static _Noreturn void fail(const char *reason) {
    fprintf(stderr, "%s\n", reason);
    exit(1);
}

void uxb_vm_init(uint64_t ram, uint64_t disk) {
    const uint64_t limit = UINT64_C(1) << 32;
    if (ram < 65536 || ram > limit || disk > limit - ram)
        fail("invalid virtual memory size");
    long page = sysconf(_SC_PAGESIZE);
    if (page <= 0) fail("invalid page size");
    // Shift the logical origin to align the file mapping, even for 65537 bytes.
    size_t pad = (page - ram % page) % page;
    size_t size = pad + ram + disk;
    unsigned char *next = mmap(NULL, size, PROT_READ | PROT_WRITE,
                               MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (next == MAP_FAILED) fail("virtual memory allocation failed");
    if (disk) {
        FILE *tmp = tmpfile();
        if (!tmp || posix_fallocate(fileno(tmp), 0, disk) != 0)
            fail("virtual disk allocation failed");
        // Replace only the reserved suffix of our own fresh mapping.
        void *view = mmap(next + pad + ram, disk, PROT_READ | PROT_WRITE,
                          MAP_SHARED | MAP_FIXED, fileno(tmp), 0);
        fclose(tmp);
        if (view == MAP_FAILED) fail("virtual disk mapping failed");
    }
    if (reserved) munmap(mapping, reserved);
    mapping = next;
    reserved = size;
    base = next + pad;
    capacity = ram + disk;
}

static unsigned char *span(uint64_t pos, uint64_t n, unsigned width) {
    if (!base) fail("virtual memory not initialized");
    if (width != 1 && width != 2 && width != 4 && width != 8)
        fail("invalid virtual memory width");
    if (pos > capacity || n > (capacity - pos) / width)
        fail("virtual memory out of bounds");
    return base + pos;
}

uint64_t uxb_vm_read(uint64_t pos, unsigned width) {
    uint64_t value = 0;
    memcpy(&value, span(pos, 1, width), width);
    return value;
}

void uxb_vm_write(uint64_t pos, uint64_t value, unsigned width) {
    memcpy(span(pos, 1, width), &value, width);
}

void uxb_vm_fill(uint64_t pos, uint64_t value, uint64_t n, unsigned width) {
    unsigned char *dst = span(pos, n, width);
    for (uint64_t i = 0; i < n; ++i) memcpy(dst + i * width, &value, width);
}

void uxb_vm_copy(uint64_t src, uint64_t dst, uint64_t n, unsigned width) {
    unsigned char *from = span(src, n, width);
    unsigned char *to = span(dst, n, width);
    memmove(to, from, n * width);
}

Text *uxb_vm_read_text(uint64_t pos, uint64_t n) {
    return uxb_text_from_bytes((const char *)span(pos, n, 1), n);
}

void uxb_vm_write_text(uint64_t pos, const Text *text, uint64_t n) {
    if (n > (text ? text->length : 0)) fail("virtual text source too short");
    unsigned char *dst = span(pos, n, 1);
    if (n) memcpy(dst, text->bytes, n);
}
