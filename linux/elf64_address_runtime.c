// Linux VARPTR: high word identifies a live binding, low word is a logical
// byte offset. A source pointer is never cast to a host address.
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <stdatomic.h>

enum { ARRAY = 1, SIGNED_CELL = 2, FLOAT32 = 4 };
typedef struct {
    int64_t lower, count;
    void *data;
    uint64_t generation;
} Descriptor;
typedef struct Binding {
    struct Binding *next;
    void *owner, *slot;
    uint64_t generation, id;
    unsigned width, flags;
} Binding;
static _Thread_local Binding *bindings;
static _Atomic uint64_t serial = 1;

static _Noreturn void fail(const char *msg) {
    fprintf(stderr, "%s\n", msg);
    exit(1);
}

#include "elf64_text_address.h"

void uxb_addr_release(void *owner) {
    Binding **link = &bindings;
    while (*link) {
        Binding *b = *link;
        if (b->owner == owner) {
            *link = b->next;
            free(b);
        } else link = &b->next;
    }
}

uint64_t uxb_addr_bind(void *slot, unsigned width, unsigned flags, void *owner) {
    if (!slot || (width != 1 && width != 2 && width != 4 && width != 8))
        fail("invalid numeric address");
    uint64_t generation = (flags & ARRAY) ? ((Descriptor *)slot)->generation : 0;
    Binding *b = bindings;
    for (; b; b = b->next) {
        if (b->slot != slot || b->owner != owner) continue;
        if (b->generation == generation) return b->id;
        break;
    }
    if (!b) {
        b = malloc(sizeof *b);
        if (!b) fail("address allocation failed");
        b->next = bindings;
        bindings = b;
    }
    uint64_t id = atomic_fetch_add(&serial, 1);
    if (id >= UINT32_MAX) fail("address space exhausted");
    *b = (Binding){b->next, owner, slot, generation, id << 32, width, flags};
    return b->id;
}

static Binding *lookup(uint64_t p) {
    for (Binding *b = bindings; b; b = b->next) {
        if (b->id != (p & ~UINT64_C(0xffffffff))) continue;
        if ((b->flags & ARRAY) && ((Descriptor *)b->slot)->generation != b->generation)
            break;
        return b;
    }
    fail("invalid or expired numeric address");
}

static uint64_t length(Binding *b) {
    if (!(b->flags & ARRAY)) return b->width;
    Descriptor *a = b->slot;
    if (!a->data || a->count < 0 || (uint64_t)a->count > UINT32_MAX / b->width)
        fail("invalid numeric array");
    return a->count * b->width;
}

uint64_t uxb_addr_move(uint64_t p, int64_t delta, int subtract) {
    TextAddress *t = text_at(p);
    if (t) {
        __int128 offset = (p - (uintptr_t)t->data) + (subtract ? -(__int128)delta : (__int128)delta);
        if (offset < 0 || offset > t->size) fail("text address out of bounds");
        return (uintptr_t)t->data + (uint64_t)offset;
    }
    // PTR TO T based on NONE supports scaled differences, never dereference.
    // Reserve sign-extended 32-bit displacements outside the binding table.
    if ((int64_t)p == (int32_t)p) {
        __int128 d = (int32_t)p + (subtract ? -(__int128)delta : (__int128)delta);
        if (d < INT32_MIN || d > INT32_MAX) fail("numeric displacement overflow");
        return (uint64_t)d;
    }
    Binding *b = lookup(p);
    __int128 offset = (uint32_t)p + (subtract ? -(__int128)delta : (__int128)delta);
    if (offset < 0 || offset > length(b)) fail("numeric address out of bounds");
    return b->id + (uint64_t)offset;
}

int64_t uxb_addr_diff(uint64_t p, uint64_t q) {
    TextAddress *t = text_at(p);
    if (t) {
        if (t != text_at(q)) fail("unrelated text addresses");
        return (int64_t)p - (int64_t)q;
    }
    if ((int64_t)p == (int32_t)p && (int64_t)q == (int32_t)q)
        return (int64_t)(int32_t)p - (int32_t)q;
    if (lookup(p) != lookup(q)) fail("unrelated numeric addresses");
    return (int64_t)(uint32_t)p - (uint32_t)q;
}

// Validate both complete spans before modifying the first destination cell.
static unsigned char *span(uint64_t p, uint64_t n, unsigned width, Binding **out) {
    if (text_at(p)) fail("read-only text address");
    Binding *b = *out = lookup(p);
    uint64_t offset = (uint32_t)p, size = length(b);
    if (width != b->width || offset % width) fail("numeric address width mismatch");
    if (offset > size || n > (size - offset) / width) fail("numeric address out of bounds");
    if (!(b->flags & ARRAY)) return b->slot;
    return (unsigned char *)((Descriptor *)b->slot)->data + (offset / width) * 8;
}

uint64_t uxb_addr_read(uint64_t p, unsigned width) {
    uint64_t bits = 0;
    TextAddress *t = text_at(p);
    if (t) {
        size_t offset = p - (uintptr_t)t->data;
        if ((width != 1 && width != 2 && width != 4 && width != 8) ||
            width > t->size - offset) fail("text address out of bounds");
        memcpy(&bits, t->data + offset, width);
        return bits;
    }
    Binding *b;
    unsigned char *cell = span(p, 1, width, &b);
    if ((b->flags & (ARRAY | FLOAT32)) == (ARRAY | FLOAT32)) {
        double value;
        memcpy(&value, cell, 8);
        float f = (float)value;
        memcpy(&bits, &f, 4);
    } else memcpy(&bits, cell, width);
    return bits;
}

void uxb_addr_write(uint64_t p, uint64_t bits, unsigned width) {
    Binding *b;
    unsigned char *cell = span(p, 1, width, &b);
    if (b->flags & FLOAT32) {
        if (b->flags & ARRAY) {
            float f;
            memcpy(&f, &bits, 4);
            double value = f;
            memcpy(cell, &value, 8);
        } else memcpy(cell, &bits, 4);
        return;
    }
    unsigned shift = 64 - 8 * width;
    bits <<= shift;
    if (b->flags & SIGNED_CELL) bits = (uint64_t)((int64_t)bits >> shift);
    else bits >>= shift;
    memcpy(cell, &bits, 8);
}

void uxb_addr_fill(uint64_t dst, uint64_t value, uint64_t n, unsigned width) {
    Binding *b;
    span(dst, n, width, &b);
    for (uint64_t i = 0; i < n; ++i) uxb_addr_write(dst + i * width, value, width);
}

// Canonical MIR passes source first and destination second.
void uxb_addr_copy(uint64_t src, uint64_t dst, uint64_t n, unsigned width) {
    Binding *a, *b;
    span(dst, n, width, &a);
    span(src, n, width, &b);
    if ((a->flags ^ b->flags) & (SIGNED_CELL | FLOAT32)) fail("numeric address type mismatch");
    for (uint64_t i = 0; i < n; ++i) {
        uint64_t off = (a == b && dst > src ? n - 1 - i : i) * width;
        uxb_addr_write(dst + off, uxb_addr_read(src + off, width), width);
    }
}
