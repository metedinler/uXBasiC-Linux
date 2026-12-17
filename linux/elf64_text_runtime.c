#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* The current ELF scalar ABI uses NUL-terminated bytes. A slot that
   hasn't executed its initializer yet represents the empty string. */
static const char *text(const char *s) { return s ? s : ""; }

static void fail(void) {
    fputs("string allocation failed\n", stderr);
    exit(1);
}

char *uxb_text_join(const char *a, const char *b) {
    a = text(a);
    b = text(b);
    size_t left = strlen(a), right = strlen(b);
    if (left > SIZE_MAX - right - 1) fail();
    char *result = malloc(left + right + 1);
    if (!result) fail();
    memcpy(result, a, left);
    memcpy(result + left, b, right + 1);
    return result;
}

char *uxb_text_copy(const char *src) { return uxb_text_join(src, ""); }

void uxb_text_store(char **slot, char *src, int transfer) {
    /* Copy before release for s = s and aliased BYREF parameters. */
    char *next = transfer ? src : uxb_text_copy(src);
    free(*slot);
    *slot = next;
}

size_t uxb_text_length(const char *src) { return strlen(text(src)); }
int uxb_text_compare(const char *a, const char *b) { return strcmp(text(a), text(b)); }
void uxb_text_print(const char *src) { fputs(text(src), stdout); }
