#include <errno.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <termios.h>
#include <unistd.h>

static int64_t row = 1, column = 1;
int64_t uxb_console_csrlin(void) { return row; }
int64_t uxb_console_pos(void) { return column; }
void uxb_console_advance(int count) { if (count > 0) column += count; }

int64_t uxb_console_cls(void) {
    row = column = 1;
    if (isatty(STDOUT_FILENO)) fputs("\033[2J\033[H", stdout);
    return 1;
}

int64_t uxb_console_locate(int64_t r, int64_t c) {
    row = r > 0 ? r : 1;
    if (c != -1) column = c > 0 ? c : 1;
    if (isatty(STDOUT_FILENO)) printf("\033[%lld;%lldH", (long long)row, (long long)column);
    return 1;
}

int64_t uxb_console_color(int64_t fg, int64_t bg) {
    static const int ansi[] = {0,4,2,6,1,5,3,7};
    if (isatty(STDOUT_FILENO)) {
        printf("\033[%dm", (fg & 8 ? 90 : 30) + ansi[fg & 7]);
        if (bg >= 0) printf("\033[%dm", (bg & 8 ? 100 : 40) + ansi[bg & 7]);
    }
    return 1;
}

static void advance(unsigned char c) {
    if (c == '\n') { ++row; column = 1; }
    else if (c == '\r') column = 1;
    else if ((c & 0xc0) != 0x80) ++column;
}

void uxb_console_char(int c) { putchar(c); advance(c); }
void uxb_console_comma(void) {
    int n = 14 - (column - 1) % 14;
    while (n--) uxb_console_char(' ');
}

typedef struct { uint64_t length; unsigned char bytes[]; } Text;
void uxb_console_text(const Text *s) {
    if (!s) return;
    fwrite(s->bytes, 1, s->length, stdout);
    for (size_t i = 0; i < s->length; ++i) advance(s->bytes[i]);
}

int64_t uxb_console_key(int blocking) {
    fflush(stdout);
    struct termios saved, raw;
    int restore = 0;
    if (tcgetattr(STDIN_FILENO, &saved) == 0) {
        raw = saved;
        raw.c_lflag &= ~(ICANON | ECHO);
        raw.c_cc[VMIN] = 1;
        raw.c_cc[VTIME] = 0;
        restore = tcsetattr(STDIN_FILENO, TCSANOW, &raw) == 0;
    }
    struct pollfd fd = { STDIN_FILENO, POLLIN, 0 };
    int ready;
    do ready = poll(&fd, 1, blocking ? -1 : 0); while (ready < 0 && errno == EINTR);
    unsigned char ch = 0;
    if (ready > 0 && (fd.revents & POLLIN)) {
        ssize_t count;
        do count = read(fd.fd, &ch, 1); while (count < 0 && errno == EINTR);
        if (count != 1) ch = 0;
    }
    if (restore) tcsetattr(fd.fd, TCSANOW, &saved);
    return ch;
}
