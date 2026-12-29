#include <emscripten/emscripten.h>
#include <emscripten/html5.h>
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
double odin_pow(double x, double y) __asm__("odin_env..pow");
double odin_pow(double x, double y) { return pow(x, y); }
double odin_fmuladd(double a, double b, double c) __asm__("odin_env..fmuladd");
double odin_fmuladd(double a, double b, double c) { return a * b + c; }
double odin_ln(double x) __asm__("odin_env..ln");
double odin_ln(double x) { return log(x); }
double odin_exp(double x) __asm__("odin_env..exp");
double odin_exp(double x) { return exp(x); }
long long odin_time_now(void) __asm__("odin_env..time_now");
long long odin_time_now(void) { return (long long)emscripten_date_now(); }
double odin_tick_now(void) __asm__("odin_env..tick_now");
double odin_tick_now(void) { return emscripten_get_now(); }
void odin_time_sleep(unsigned ms) __asm__("odin_env..time_sleep");
void odin_time_sleep(unsigned ms) {} // can't block a browser's main thread, odin.js does nothing too
void odin_write(int fd, const void *p, size_t n) __asm__("odin_env..write");
void odin_write(int fd, const void *p, size_t n) { write(fd, p, n); }
void odin_rand_bytes(void *p, size_t n) __asm__("odin_env..rand_bytes");
void odin_rand_bytes(void *p, size_t n) { for (size_t i = 0; i < n; i += 256) getentropy((char *)p + i, n - i < 256 ? n - i : 256); }
