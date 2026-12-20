#include <math.h>
#include <stddef.h>
#include <unistd.h>

// emscripten calls main(); Odin's entry point is _start.
extern void _start(void);
int main(void) { _start(); return 0; }

// Odin's js runtime imports these from its own odin.js, which emscripten doesn't use.
// Defining the symbols here resolves those imports at link time.
double odin_sin(double x) __asm__("odin_env..sin");
double odin_sin(double x) { return sin(x); }
double odin_cos(double x) __asm__("odin_env..cos");
double odin_cos(double x) { return cos(x); }
void odin_write(int fd, const void *p, size_t n) __asm__("odin_env..write");
void odin_write(int fd, const void *p, size_t n) { write(fd, p, n); }
void odin_rand_bytes(void *p, size_t n) __asm__("odin_env..rand_bytes");
void odin_rand_bytes(void *p, size_t n) { for (size_t i = 0; i < n; i += 256) getentropy((char *)p + i, n - i < 256 ? n - i : 256); }
