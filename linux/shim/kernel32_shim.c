#define _GNU_SOURCE
#include <dlfcn.h>
#include <unistd.h>
#include <string.h>
void *LoadLibraryA(const char *n) {
    if (!n) return NULL;
    const char *base = strrchr(n, '\\');
    base = base ? base + 1 : n;
    if (!strcasecmp(base, "uxffi.dll")) n = "libuxffi.so";
    if (!strcasecmp(base, "uxb_bigfp.dll")) n = "libuxb_bigfp.so";
    return dlopen(n, RTLD_NOW | RTLD_GLOBAL);
}
void *GetProcAddress(void *h, const char *s) { return dlsym(h, s); }
int FreeLibrary(void *h) { return h ? dlclose(h) == 0 : 0; }
unsigned GetModuleFileNameA(void *h, char *buf, unsigned n) {
    ssize_t r = readlink("/proc/self/exe", buf, n ? n - 1 : 0);
    if (r < 0) return 0;
    buf[r] = 0; return (unsigned)r;
}

/* ---- Dosya/bellek API'leri: yalniz baglama icin. Windows'a ozgu yurutulebilir-bellek yolu Linux'ta desteklenmez. ---- */
#include <fcntl.h>
#include <stdlib.h>
#include <stdio.h>
#include <errno.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <stdint.h>
#include <pthread.h>
#define INVALID_HANDLE ((void *)(long)-1)

int CloseHandle(void *h) { return (h && h != INVALID_HANDLE) ? close((int)(long)h) == 0 : 0; }
void *CreateFileA(const char *n, unsigned acc, unsigned share, void *sec, unsigned disp, unsigned flags, void *tmpl) {
    (void)share; (void)sec; (void)flags; (void)tmpl;
    int f = (acc & 0x40000000u) ? ((acc & 0x80000000u) ? O_RDWR : O_WRONLY) : O_RDONLY;
    if (disp == 1 || disp == 2) f |= O_CREAT;      /* CREATE_NEW / CREATE_ALWAYS */
    if (disp == 2 || disp == 5) f |= O_TRUNC;
    int fd = open(n, f | O_CLOEXEC, 0644);
    if (fd >= 0 && (flags & 0x04000000u) && unlink(n)) {
        close(fd);
        return INVALID_HANDLE;
    }
    return fd < 0 ? INVALID_HANDLE : (void *)(long)fd;
}
/* VIRTUAL uses unnamed read/write file mappings. Each view survives closing
   either handle. Retain its byte count for the Windows-style unmap API. */
struct mapped_view { void *base; size_t length; struct mapped_view *next; };
static struct mapped_view *views;
static pthread_mutex_t view_lock = PTHREAD_MUTEX_INITIALIZER;

void *CreateFileMappingA(void *f, void *s, unsigned p, unsigned hi, unsigned lo, const char *n) {
    (void)s;
    uint64_t bytes = ((uint64_t)hi << 32) | lo;
    if (!f || f == INVALID_HANDLE || p != 4 || n || !bytes || bytes > INT64_MAX) return NULL;
    int fd = fcntl((int)(intptr_t)f, F_DUPFD_CLOEXEC, 3);
    if (fd < 0) return NULL;
    struct stat st;
    if (fstat(fd, &st) || !S_ISREG(st.st_mode) ||
        ((uint64_t)st.st_size < bytes && ftruncate(fd, (off_t)bytes))) {
        close(fd);
        return NULL;
    }
    return (void *)(intptr_t)fd;
}

void *MapViewOfFile(void *h, unsigned access, unsigned hi, unsigned lo, unsigned long n) {
    if (!h || h == INVALID_HANDLE || access != 0xf001f || !n) return NULL;
    int fd = (int)(intptr_t)h;
    uint64_t offset = ((uint64_t)hi << 32) | lo;
    struct stat st;
    if (fstat(fd, &st) || offset > (uint64_t)st.st_size || n > (uint64_t)st.st_size - offset) return NULL;
    struct mapped_view *v = malloc(sizeof *v);
    if (!v) return NULL;
    void *base = mmap(NULL, n, PROT_READ | PROT_WRITE, MAP_SHARED, fd, (off_t)offset);
    if (base == MAP_FAILED) { free(v); return NULL; }
    pthread_mutex_lock(&view_lock);
    *v = (struct mapped_view){base, n, views};
    views = v;
    pthread_mutex_unlock(&view_lock);
    return base;
}

int UnmapViewOfFile(const void *p) {
    int ok = 0;
    pthread_mutex_lock(&view_lock);
    struct mapped_view **link = &views;
    while (*link && (*link)->base != p) link = &(*link)->next;
    if (*link && !munmap((*link)->base, (*link)->length)) {
        struct mapped_view *old = *link;
        *link = old->next;
        free(old);
        ok = 1;
    }
    pthread_mutex_unlock(&view_lock);
    return ok;
}
unsigned GetTempPathA(unsigned n, char *buf) {
    const char *t = "/tmp/"; unsigned l = (unsigned)strlen(t);
    if (n > l) memcpy(buf, t, l + 1);
    return l;
}
unsigned GetTempFileNameA(const char *path, const char *prefix, unsigned unique, char *out) {
    (void)unique;
    snprintf(out, 260, "%s%sXXXXXX", path, prefix ? prefix : "");
    int fd = mkstemp(out);
    if (fd < 0) return 0;
    close(fd);
    return 1;
}
/* Consult the current process's mapping permissions without reading or
   modifying program data. This is a snapshot, not a lifetime guarantee. */
static int bad_ptr(const void *p, unsigned long n, int wr) {
    if (!n) return 0;
    uintptr_t start = (uintptr_t)p;
    if (!start || n > UINTPTR_MAX - start) return 1;
    uintptr_t end = start + n;
    FILE *maps = fopen("/proc/self/maps", "re");
    if (!maps) return 1;
    char *line = NULL;
    size_t size = 0;
    while (start < end && getline(&line, &size, maps) >= 0) {
        unsigned long lo, hi;
        char perms[5];
        if (sscanf(line, "%lx-%lx %4s", &lo, &hi, perms) != 3) break;
        if (hi <= start) continue;
        if (lo > start || perms[wr ? 1 : 0] != (wr ? 'w' : 'r')) break;
        start = hi;
    }
    free(line);
    fclose(maps);
    return start < end;
}
int IsBadReadPtr(const void *p, unsigned long n) { return bad_ptr(p, n, 0); }
int IsBadWritePtr(void *p, unsigned long n) { return bad_ptr(p, n, 1); }

int _getpid(void) { return getpid(); }
/* The Linux launcher sets the search path before process startup. */
int SetDllDirectoryA(const char *dir) { (void)dir; return 0; }
void *LoadLibraryExA(const char *name, void *file, unsigned flags) {
    (void)flags;
    if (!name || file || name[0] != '/') return NULL;
    return dlopen(name, RTLD_NOW | RTLD_LOCAL);
}

/* Package probe: distinguish missing destinations from links and special files. */
#include <errno.h>
int uxb_package_kind(const char *path) {
    struct stat st;
    if (lstat(path, &st)) return errno == ENOENT ? 0 : -1;
    return S_ISDIR(st.st_mode) ? 2 : S_ISREG(st.st_mode) ? 1 : -1;
}
