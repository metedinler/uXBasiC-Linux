#include <stdint.h>
#include <stddef.h>
#include <string.h>

typedef struct {
    size_t length;
    char bytes[];
} Text;

extern int64_t __uxb_rt_graphemes(const char *);
extern int64_t __uxb_rt_cplen(const char *);
extern int64_t __uxb_rt_utf16len(const char *);
extern int64_t __uxb_rt_asciilen(const char *);
extern int64_t __uxb_rt_cpwidth(const char *, int64_t);

/* U+0000 counts once and forces a grapheme break on both sides. Count
   NUL-delimited runs through the shared Unicode implementation. ELF strings
   always have an additional terminator at bytes[length]. */
static int64_t measure(const Text *s, int64_t (*count)(const char *)) {
    if (!s) return 0;
    const char *p = s->bytes, *end = p + s->length;
    int64_t units = 0;
    while (p < end) {
        const char *zero = memchr(p, 0, (size_t)(end - p));
        units += count(p);
        if (!zero) break;
        ++units;
        p = zero + 1;
    }
    return units;
}

int64_t uxb_unicode_graphemes(const Text *s) { return measure(s, __uxb_rt_graphemes); }
int64_t uxb_unicode_cplen(const Text *s) { return measure(s, __uxb_rt_cplen); }
int64_t uxb_unicode_utf16len(const Text *s) { return measure(s, __uxb_rt_utf16len); }
int64_t uxb_unicode_asciilen(const Text *s) { return measure(s, __uxb_rt_asciilen); }
int64_t uxb_unicode_cpwidth(const Text *s, int64_t offset) {
    if (!s || offset < 0 || (uint64_t)offset >= s->length) return 1;
    char lead[2] = {s->bytes[offset], 0};
    return __uxb_rt_cpwidth(lead, 0);
}
