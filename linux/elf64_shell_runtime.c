#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { uint64_t length; unsigned char bytes[]; } Text;
extern void uxb_text_store(void *, Text *, int);
extern int uxb_shell_run(const char *, const char *, int, char *, int, char *, int, int *);
extern int uxb_shell_start(const char *, const char *, const char *, const char *, int *);
extern int uxb_text_file_write(const char *, const char *);

/* Stack layout emitted by ElfShellCall, one qword per MIR option. */
typedef struct {
    const Text *command;
    int64_t nowait, timeout;
    const Text *run_path, *out_path, *err_path;
    void *out_var, *err_var;
} ShellCall;
_Static_assert(sizeof(ShellCall) == 64, "SHELL ABI");

static void fail(const char *message) {
    fprintf(stderr, "SHELL failed: %s\n", message);
    exit(1);
}

static const char *value(const Text *s) {
    return s ? (const char *)s->bytes : "";
}

static void capture(void *slot, const char *bytes) {
    if (!slot) return;
    size_t n = strlen(bytes);
    Text *s = malloc(sizeof *s + n + 1);
    if (!s) fail("string allocation failed");
    s->length = n;
    memcpy(s->bytes, bytes, n + 1);
    uxb_text_store(slot, s, 1);
}

int64_t uxb_shell_dispatch(const ShellCall *args) {
    const char *cmd = value(args->command), *dir = value(args->run_path);
    const char *out = value(args->out_path), *err = value(args->err_path);
    int status = 0;
    if (!cmd[strspn(cmd, " \t\r\n")]) fail("empty shell command");
    if (args->nowait) {
        if (args->timeout) fail("NOWAIT cannot use TIMEOUT");
        if (args->out_var || args->err_var) fail("NOWAIT cannot use OUTVAR/ERRVAR");
        if (!uxb_shell_start(cmd, dir, out, err, &status)) fail("NOWAIT launch failed");
        return status;
    }
    enum { capacity = 65536 }; /* Same capture limit as the interpreter bridge. */
    char *data = calloc(2, capacity);
    if (!data) fail("capture allocation failed");
    char *errors = data + capacity;
    int timeout = args->timeout < 0 ? 0 : (int)args->timeout;
    if (!uxb_shell_run(cmd, dir, timeout, data, capacity, errors, capacity, &status)
        && status != 124) fail(*errors ? errors : "launch failed");
    if (*out && !uxb_text_file_write(out, data)) fail("OUTPATH write failed");
    if (*err && !uxb_text_file_write(err, errors)) fail("ERRPATH write failed");
    capture(args->out_var, data);
    capture(args->err_var, errors);
    free(data);
    return status;
}

#ifdef UXB_NODE_SHELL
/* Synchronous IPC for Node and WASM. The native runtime returns C strings. */
static Text *input(const char *arg) {
    Text *slot = NULL;
    capture(&slot, arg);
    return slot;
}

int main(int argc, char **argv) {
    if (argc != 7) return 2;
    Text *output = NULL, *errors = NULL;
    ShellCall call = {input(argv[1]), atoi(argv[2]), strtoll(argv[3], NULL, 10),
                      input(argv[4]), input(argv[5]), input(argv[6]), NULL, NULL};
    if (!call.nowait) {
        call.out_var = &output;
        call.err_var = &errors;
    }
    int status = (int)uxb_shell_dispatch(&call);
    printf("%s%c%s%c%d", value(output), 0, value(errors), 0, status);
    free(output);
    free(errors);
    free((void *)call.command);
    free((void *)call.run_path);
    free((void *)call.out_path);
    free((void *)call.err_path);
    return 0;
}
#endif
