/* POSIX implementation of the narrow numeric worker API. The event is a
   manual-reset stop flag. Only the parent joins and releases handles. */
#define _GNU_SOURCE
#include <pthread.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>

typedef struct {
    pthread_t thread;
    uint32_t (*entry)(void *);
    void *context;
    atomic_int signalled;
    int joined;
} worker_handle;

static void *run_numeric(void *arg) {
    worker_handle *h = arg;
    h->entry(h->context);
    return NULL;
}

void *uxb_worker_thread(void *security, size_t stack, uint32_t (*entry)(void *),
                        void *context, uint32_t flags, uint32_t *id) {
    if (security || stack || !entry || flags || id) return NULL;
    worker_handle *h = calloc(1, sizeof *h);
    if (!h) return NULL;
    h->entry = entry;
    h->context = context;
    if (pthread_create(&h->thread, NULL, run_numeric, h)) {
        free(h);
        return NULL;
    }
    return h;
}

void *uxb_worker_event(void *security, int manual, int initial, void *name) {
    if (security || !manual || name) return NULL;
    worker_handle *h = calloc(1, sizeof *h);
    if (h) atomic_init(&h->signalled, !!initial);
    return h;
}

int uxb_worker_signal(worker_handle *h) {
    if (!h || h->entry) return 0;
    atomic_store(&h->signalled, 1);
    return 1;
}

uint32_t uxb_worker_wait(worker_handle *h, uint32_t timeout) {
    if (!h) return UINT32_MAX;
    if (!h->entry) return atomic_load(&h->signalled) ? 0 : 258;
    if (h->joined) return 0;
    int rc = timeout == UINT32_MAX ? pthread_join(h->thread, NULL)
                                   : pthread_tryjoin_np(h->thread, NULL);
    if (rc) return 258;
    h->joined = 1;
    return 0;
}

int uxb_worker_close(worker_handle *h) {
    if (!h || (h->entry && !h->joined)) return 0;
    free(h);
    return 1;
}
