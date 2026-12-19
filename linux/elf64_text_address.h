#ifndef UXB_ELF_TEXT_ADDRESS_H
#define UXB_ELF_TEXT_ADDRESS_H
#include <iconv.h>
#include <pthread.h>

// Stable, read-only payloads. Only addresses within a registered allocation
// participate in string pointer arithmetic. No host data is read through p.
typedef struct TextAddress {
    struct TextAddress *next;
    size_t size;
    int wide;
    unsigned char data[];
} TextAddress;

static TextAddress *text_pool;
static pthread_mutex_t text_lock = PTHREAD_MUTEX_INITIALIZER;

uint64_t uxb_addr_text(const void *descriptor, int wide) {
    uint64_t n = 0;
    if (descriptor) memcpy(&n, descriptor, sizeof n);
    if (n > INT32_MAX) fail("text address too large");
    const unsigned char *src = descriptor ? (const unsigned char *)descriptor + sizeof n : NULL;
    size_t capacity = (n + 1) * (wide ? 2 : 1);
    TextAddress *entry = malloc(sizeof *entry + capacity);
    if (!entry) fail("text address allocation failed");
    entry->wide = wide;
    entry->size = capacity;
    if (wide && n) {
        iconv_t cd = iconv_open("UTF-16LE", "UTF-8");
        if (cd == (iconv_t)-1) fail("UTF-16 converter unavailable");
        char *from = (char *)src, *to = (char *)entry->data;
        size_t input = n, output = capacity - 2;
        size_t status = iconv(cd, &from, &input, &to, &output);
        iconv_close(cd);
        if (status == (size_t)-1 || input) fail("invalid UTF-8 in WSTRPTR");
        entry->size -= output;
    } else if (n) memcpy(entry->data, src, n);
    size_t terminator = wide ? 2 : 1;
    memset(entry->data + entry->size - terminator, 0, terminator);
    pthread_mutex_lock(&text_lock);
    for (TextAddress *t = text_pool; t; t = t->next) {
        if (t->wide == wide && t->size == entry->size &&
            !memcmp(t->data, entry->data, t->size)) {
            pthread_mutex_unlock(&text_lock);
            free(entry);
            return (uintptr_t)t->data;
        }
    }
    entry->next = text_pool;
    text_pool = entry;
    pthread_mutex_unlock(&text_lock);
    return (uintptr_t)entry->data;
}

static TextAddress *text_at(uint64_t p) {
    pthread_mutex_lock(&text_lock);
    TextAddress *t = text_pool;
    while (t) {
        uintptr_t start = (uintptr_t)t->data;
        if (p >= start && p - start <= t->size) break;
        t = t->next;
    }
    pthread_mutex_unlock(&text_lock);
    return t;
}
#endif
