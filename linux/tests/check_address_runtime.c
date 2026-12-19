// Private ABI test for address lifetime, including a frame reused at the same address.
#include <assert.h>
#include "../elf64_address_runtime.c"

int main(void) {
    uint64_t cells[3] = {1, 2, 3};
    Descriptor array = {2, 3, cells, 1};
    int frame = 0;
    uint64_t p = uxb_addr_bind(&array, 2, ARRAY | SIGNED_CELL, &frame);
    assert(p == uxb_addr_bind(&array, 2, ARRAY | SIGNED_CELL, &frame));
    uint64_t q = uxb_addr_move(p, 2, 0);
    assert(uxb_addr_diff(q, p) == 2);
    uxb_addr_copy(p, q, 2, 2);
    assert(cells[0] == 1 && cells[1] == 1 && cells[2] == 2);
    ++array.generation;
    uint64_t fresh = uxb_addr_bind(&array, 2, ARRAY | SIGNED_CELL, &frame);
    assert(fresh != p);
    uxb_addr_fill(fresh, 65535, 2, 2);
    assert(cells[0] == UINT64_MAX && cells[1] == UINT64_MAX && cells[2] == 2);
    assert(uxb_addr_read(fresh, 2) == 65535);
    uxb_addr_release(&frame);
    assert(!bindings);
    assert(uxb_addr_bind(&array, 2, ARRAY | SIGNED_CELL, &frame) != fresh);
    uxb_addr_release(&frame);
    assert(!bindings);
    puts("PASS numeric address lifetime");
}
