#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Matches ElfLiteral's aligned .quad followed by payload and a spare NUL.
   Only the byte count defines the end. NULL is an uninitialized empty slot. */
typedef struct {
    uint64_t length;
    unsigned char bytes[];
} Text;

static void fail(const char *message) {
    fprintf(stderr, "%s\n", message);
    exit(1);
}

size_t uxb_text_length(const Text *s) { return s ? s->length : 0; }

static Text *allocate(size_t count) {
    if (count > INT32_MAX) fail("string length overflow");
    Text *s = malloc(sizeof *s + count + 1);
    if (!s) fail("string allocation failed");
    s->length = count;
    s->bytes[count] = 0;
    return s;
}

Text *uxb_text_join(const Text *a, const Text *b) {
    size_t left = uxb_text_length(a), right = uxb_text_length(b);
    if (left > SIZE_MAX - right) fail("string length overflow");
    Text *result = allocate(left + right);
    if (left) memcpy(result->bytes, a->bytes, left);
    if (right) memcpy(result->bytes + left, b->bytes, right);
    return result;
}

Text *uxb_text_copy(const Text *src) { return uxb_text_join(src, NULL); }

void uxb_text_store(Text **slot, Text *src, int transfer) {
    /* Copy before release for s = s and aliased BYREF parameters. */
    Text *next = transfer ? src : uxb_text_copy(src);
    free(*slot);
    *slot = next;
}

int uxb_text_compare(const Text *a, const Text *b) {
    size_t left = uxb_text_length(a), right = uxb_text_length(b);
    size_t common = left < right ? left : right;
    int order = common ? memcmp(a->bytes, b->bytes, common) : 0;
    return order ? order : (left > right) - (left < right);
}

void uxb_text_print(const Text *s) {
    if (s) fwrite(s->bytes, 1, s->length, stdout);
}

Text *uxb_text_chr(int64_t code) {
    if (code < 0 || code > 255) fail("CHR range error");
    Text *s = allocate(1);
    s->bytes[0] = (unsigned char)code;
    return s;
}

int64_t uxb_text_asc(const Text *s) {
    if (!uxb_text_length(s)) fail("ASC empty string");
    return s->bytes[0];
}

static Text *slice(const Text *s, size_t offset, size_t count) {
    size_t length = uxb_text_length(s);
    if (offset >= length) return allocate(0);
    if (count > length - offset) count = length - offset;
    Text *result = allocate(count);
    memcpy(result->bytes, s->bytes + offset, count);
    return result;
}

Text *uxb_text_mid(const Text *s, int64_t start, int64_t count) {
    if (start < 1) fail("MID start must be >= 1");
    if (count < 0) fail("MID length must be >= 0");
    return slice(s, start - 1, count);
}

Text *uxb_text_left(const Text *s, int64_t count) {
    if (count < 0) fail("LEFT length must be >= 0");
    return slice(s, 0, count);
}

Text *uxb_text_right(const Text *s, int64_t count) {
    if (count < 0) fail("RIGHT length must be >= 0");
    size_t length = uxb_text_length(s);
    return slice(s, (size_t)count < length ? length - count : 0, count);
}

void uxb_text_unhandled(Text *message) {
    fputs("uncaught THROW/ASSERT ", stderr);
    fwrite(message->bytes, 1, message->length, stderr);
    fputc('\n', stderr);
    free(message);
    exit(1);
}

Text *uxb_text_repeat(int64_t count, int64_t code) {
    if (count < 0) fail("STRING count must be >= 0");
    if (count > 65535) fail("STRING count too large");
    if (code < 0 || code > 255) fail("STRING char code range error");
    Text *s = allocate(count);
    memset(s->bytes, (int)code, count);
    return s;
}

Text *uxb_text_repeat_first(int64_t count, const Text *s) {
    if (!uxb_text_length(s)) fail("STRING char arg empty");
    return uxb_text_repeat(count, s->bytes[0]);
}

Text *uxb_text_space(int64_t count) {
    if (count < 0) fail("SPACE count must be >= 0");
    if (count > 65535) fail("SPACE count too large");
    return uxb_text_repeat(count, ' ');
}

/* The byte-string builtins do not apply locale-specific Unicode folding. */
static Text *change_case(const Text *s, unsigned char from, unsigned char to) {
    Text *r = uxb_text_copy(s);
    for (size_t i = 0; i < r->length; ++i) {
        unsigned char c = r->bytes[i];
        if (c >= from && c < from + 26) r->bytes[i] = c - from + to;
    }
    return r;
}

Text *uxb_text_upper(const Text *s) { return change_case(s, 'a', 'A'); }
Text *uxb_text_lower(const Text *s) { return change_case(s, 'A', 'a'); }

static Text *trim_spaces(const Text *s, int left, int right) {
    size_t begin = 0, end = uxb_text_length(s);
    if (left) while (begin < end && s->bytes[begin] == ' ') ++begin;
    if (right) while (end > begin && s->bytes[end - 1] == ' ') --end;
    return slice(s, begin, end - begin);
}

Text *uxb_text_ltrim(const Text *s) { return trim_spaces(s, 1, 0); }
Text *uxb_text_rtrim(const Text *s) { return trim_spaces(s, 0, 1); }
Text *uxb_text_trim(const Text *s) { return trim_spaces(s, 1, 1); }

Text *uxb_text_integer(uint64_t value, int is_unsigned) {
    char buf[32];
    int len = is_unsigned ? snprintf(buf, sizeof buf, "%llu", (unsigned long long)value)
                          : snprintf(buf, sizeof buf, "%lld", (long long)value);
    Text *s = allocate(len);
    memcpy(s->bytes, buf, len);
    return s;
}
