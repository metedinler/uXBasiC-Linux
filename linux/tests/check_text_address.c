#include <assert.h>
#include "../elf64_address_runtime.c"

int main(void) {
    struct { uint64_t size; unsigned char bytes[4]; } s = {3, {'A', 0, 'B', 0}};
    uint64_t narrow = uxb_addr_text(&s, 0);
    uint64_t wide = uxb_addr_text(&s, 1);
    assert(narrow != wide);
    assert(uxb_addr_read(narrow, 4) == 0x00420041);
    assert(uxb_addr_read(wide, 8) == UINT64_C(0x0000004200000041));
    assert(uxb_addr_diff(uxb_addr_move(wide, 6, 0), wide) == 6);
    s.bytes[0] = 'X';
    assert(uxb_addr_text(&s, 0) != narrow);
    assert(uxb_addr_read(narrow, 1) == 'A');
    s.bytes[0] = 'A';
    assert(uxb_addr_text(&s, 1) == wide);
    assert(uxb_addr_read(uxb_addr_text(NULL, 1), 2) == 0);
    puts("PASS text address lifetime and embedded NUL");
}
