#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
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

/* Signed inputs arrive sign-extended. Preserve the full two's complement. */
Text *uxb_text_radix(uint64_t value, unsigned bits) {
    static const char digits[] = "0123456789ABCDEF";
    unsigned char buf[64];
    size_t start = sizeof buf;
    if (bits != 1 && bits != 3 && bits != 4) fail("invalid radix");
    const unsigned mask = (1u << bits) - 1;
    do {
        buf[--start] = digits[value & mask];
        value >>= bits;
    } while (value);
    Text *out = allocate(sizeof buf - start);
    memcpy(out->bytes, buf + start, out->length);
    return out;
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
void *uxb_each_text_copy(const void *source) { return uxb_text_copy(source); }

void uxb_text_store(void *slot, Text *src, int transfer) {
    /* Copy before release for s = s and aliased BYREF parameters. */
    Text *next = transfer ? src : uxb_text_copy(src);
    Text *old;
    memcpy(&old, slot, sizeof old);
    free(old);
    memcpy(slot, &next, sizeof next);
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

/* Opaque handles prevent a stale alias from addressing a reused allocation.
   Multiple narrow numeric fields can share one aligned word. */
enum FieldKind { UNUSED_FIELD, NUMBER_FIELD, TEXT_FIELD, REFERENCE_FIELD };
typedef struct {
    enum FieldKind kind;
    union { uint64_t reference; Text *text; unsigned char bytes[8]; };
} FieldWord;
typedef struct Object {
    struct Object *next;
    uint64_t handle;
    void (*destroy)(uint64_t);
    uint32_t class_id;
    int deleting;
    size_t size;
    FieldWord fields[];
} Object;

static Object *objects;
static uint64_t next_handle;

static Object **find_object(uint64_t handle) {
    Object **link = &objects;
    while (*link && (*link)->handle != handle) link = &(*link)->next;
    return link;
}

static Object **lookup_object(uint64_t handle) {
    Object **link = find_object(handle);
    if (!*link) fail("invalid object reference");
    return link;
}

uint64_t uxb_object_new(uint32_t bytes, void (*destroy)(uint64_t), uint32_t class_id) {
    if (bytes < 8 || next_handle == UINT64_MAX) fail("invalid object layout");
    size_t count = (bytes - 1) / 8;
    Object *obj = calloc(1, sizeof *obj + count * sizeof(FieldWord));
    if (!obj) fail("object allocation failed");
    obj->handle = ++next_handle;
    obj->destroy = destroy;
    obj->class_id = class_id;
    obj->size = bytes;
    obj->next = objects;
    objects = obj;
    return obj->handle;
}

uint32_t uxb_object_check(uint64_t handle) {
    return (*lookup_object(handle))->class_id;
}

uint32_t uxb_object_method(uint64_t handle, const char *method) {
    Object *obj = *find_object(handle);
    if (!obj) {
        fprintf(stderr, "method call on a null object reference: %s\n", method);
        exit(1);
    }
    return obj->class_id;
}

void uxb_object_bad_target(void) {
    fail("invalid virtual method target");
}

static FieldWord *object_word(uint64_t handle, uint32_t offset, uint32_t width,
                              enum FieldKind kind) {
    Object *obj = *find_object(handle);
    if (!obj) fail("field access on a null object reference");
    if ((width != 1 && width != 2 && width != 4 && width != 8) ||
        offset < 8 || offset % width || offset > obj->size - width)
        fail("invalid object field offset");
    FieldWord *word = &obj->fields[offset / 8 - 1];
    if (word->kind && word->kind != kind) fail("conflicting object field types");
    word->kind = kind;
    return word;
}

Text **uxb_object_field(uint64_t handle, uint32_t offset) {
    return &object_word(handle, offset, 8, TEXT_FIELD)->text;
}

/* A field holds a handle, not an owning pointer. Only DELETE runs a
   destructor, and clearing this field must not clear aliases. */
uint64_t *uxb_object_reference(uint64_t handle, uint32_t offset) {
    return &object_word(handle, offset, 8, REFERENCE_FIELD)->reference;
}

void *uxb_object_number(uint64_t handle, uint32_t offset, uint32_t width) {
    return object_word(handle, offset, width, NUMBER_FIELD)->bytes + offset % 8;
}

void uxb_object_delete(uint64_t handle) {
    if (!handle) return;
    Object *obj = *find_object(handle);
    if (!obj || obj->deleting) return;
    obj->deleting = 1;
    if (obj->destroy) obj->destroy(handle);
    // User code may have allocated or deleted other objects during the call.
    *lookup_object(handle) = obj->next;
    for (size_t i = 0; i < (obj->size - 1) / 8; ++i)
        if (obj->fields[i].kind == TEXT_FIELD) free(obj->fields[i].text);
    free(obj);
}

/* Copy a borrowed runtime value before its temporary slot can be reused. */
Text *uxb_text_from_bytes(const char *bytes, size_t count) {
    Text *result = allocate(count);
    if (count) memcpy(result->bytes, bytes, count);
    return result;
}

// INSTR positions are one-based byte offsets. Keep embedded NULs searchable.
int64_t uxb_text_instr(const Text *text, const Text *needle, int64_t start) {
    const size_t length = uxb_text_length(text);
    const size_t count = uxb_text_length(needle);
    if (start < 1) fail("INSTR start must be >= 1");
    size_t offset = (size_t)(start - 1);
    if (offset > length || count > length - offset) return 0;
    if (!count) return start;
    const unsigned char *p = memmem(text->bytes + offset, length - offset,
                                    needle->bytes, count);
    return p ? (p - text->bytes) + 1 : 0;
}

/* The MIR string iterator captures its source even for a LIVE variable.
   NEXT lends the current item to the normal copying text store. */
typedef struct {
    Text *source, *item;
    size_t position;
} TextEach;
_Static_assert(sizeof(TextEach) == 24, "ELF64 string EACH frame");

void uxb_string_each_close(TextEach *it) {
    free(it->source);
    free(it->item);
    *it = (TextEach){0};
}

TextEach *uxb_string_each_open(TextEach *it, const Text *source) {
    uxb_string_each_close(it);
    it->source = uxb_text_copy(source);
    return it;
}

Text *uxb_string_each_next(TextEach *it) {
    const Text *s = it->source;
    if (it->position >= uxb_text_length(s)) return NULL;
    const unsigned char *p = s->bytes + it->position;
    size_t width = (*p & 0xe0) == 0xc0 ? 2 : (*p & 0xf0) == 0xe0 ? 3 :
                   (*p & 0xf8) == 0xf0 ? 4 : 1;
    if (width > s->length - it->position) width = s->length - it->position;
    free(it->item);
    it->item = uxb_text_from_bytes((const char *)p, width);
    it->position += width;
    return it->item;
}

/* ISTYPE is a predicate. An empty or deleted handle matches no class,
   including class zero. Method invocation still uses the checked lookup. */
int32_t uxb_object_class_or_none(uint64_t handle) {
    Object *obj = *find_object(handle);
    return obj ? (int32_t)obj->class_id : -1;
}
