#include "../elf64_virtual_runtime.c"
#include <assert.h>

int main(void) {
    // The RAM size deliberately does not end on a page boundary.
    uxb_vm_init(65537, 8192);
    uint64_t v = UINT64_C(0x8877665544332211);
    uxb_vm_write(65533, v, 8);
    assert(uxb_vm_read(65537, 1) == 0x55);
    uxb_vm_copy(65533, 65534, 8, 1);
    assert(uxb_vm_read(65534, 8) == v);
    uxb_vm_copy(65534, 65532, 8, 1);
    assert(uxb_vm_read(65532, 8) == v);
    uxb_vm_fill(65535, 0x1234, 3, 2);
    assert(uxb_vm_read(65537, 4) == 0x12341234);
    Text *s = uxb_text_from_bytes("A\0B", 3);
    uxb_vm_write_text(65536, s, 3);
    free(s);
    Text *copy = uxb_vm_read_text(65536, 3);
    uxb_vm_init(65537, 8192);
    assert(uxb_vm_read(65536, 4) == 0);
    assert(copy->length == 3 && !memcmp(copy->bytes, "A\0B", 3));
    free(copy);
    puts("PASS virtual memory boundary and lifetime");
}
