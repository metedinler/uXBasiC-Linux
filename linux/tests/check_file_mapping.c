/* Build with linux/shim/kernel32_shim.c -ldl -pthread. */
#include <assert.h>
#include <unistd.h>
#include <stdlib.h>
#include <stdio.h>

extern void *CreateFileA(const char *, unsigned, unsigned, void *, unsigned, unsigned, void *);
extern void *CreateFileMappingA(void *, void *, unsigned, unsigned, unsigned, const char *);
extern void *MapViewOfFile(void *, unsigned, unsigned, unsigned, unsigned long);
extern int UnmapViewOfFile(const void *);
extern int CloseHandle(void *);
extern int IsBadWritePtr(void *, unsigned long);
extern int IsBadReadPtr(const void *, unsigned long);

int main(void) {
    char path[] = "/tmp/uxb-mapping-XXXXXX";
    int tmp = mkstemp(path);
    assert(tmp >= 0);
    close(tmp);
    void *file = CreateFileA(path, 0xc0000000, 0, NULL, 2, 0x04000000, NULL);
    assert(file && file != (void *)-1);
    assert(access(path, F_OK) == -1);
    assert(!CreateFileMappingA(file, NULL, 4, 0, 0, NULL));
    void *mapping = CreateFileMappingA(file, NULL, 4, 0, 65536, NULL);
    assert(mapping && CloseHandle(file));
    assert(!MapViewOfFile(mapping, 0xf001f, 0, 0, 65537));
    unsigned char *a = MapViewOfFile(mapping, 0xf001f, 0, 0, 65536);
    unsigned char *b = MapViewOfFile(mapping, 0xf001f, 0, 0, 65536);
    assert(a && b && a != b && CloseHandle(mapping));
    a[65535] = 42;
    a[0] = 2;
    assert(!IsBadReadPtr(a, 65536) && !IsBadWritePtr(a, 65536));
    assert(a[0] == 2 && a[4096] == 0 && a[65535] == 42);
    assert(IsBadWritePtr(NULL, 1) && IsBadReadPtr(NULL, 1));
    assert(b[65535] == 42 && UnmapViewOfFile(a));
    assert(b[65535] == 42 && UnmapViewOfFile(b));
    assert(!UnmapViewOfFile(NULL));
    puts("PASS VIRTUAL file mapping");
}
