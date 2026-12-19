#include "../shim/isolated_worker.c"
#include <assert.h>
#include <stdio.h>

static uint32_t until_cancel(void *stop) {
    while (uxb_worker_wait(stop, 0) == 258) { }
    return 0;
}

int main(void) {
    for (int i = 0; i < 100; ++i) {
        worker_handle *stop = uxb_worker_event(NULL, 1, 0, NULL);
        assert(stop && uxb_worker_wait(stop, 0) == 258);
        worker_handle *job = uxb_worker_thread(NULL, 0, until_cancel, stop, 0, NULL);
        assert(job && uxb_worker_wait(job, 0) == 258);
        assert(!uxb_worker_close(job));
        assert(uxb_worker_signal(stop));
        assert(uxb_worker_wait(job, UINT32_MAX) == 0);
        assert(uxb_worker_close(job));
        assert(uxb_worker_close(stop));
    }
    puts("PASS 100 isolated thread cancellations");
}
