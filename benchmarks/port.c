#include "coremark.h"
#include <stdarg.h>
volatile ee_s32 seed1_volatile = SEED, seed2_volatile = SEED, seed3_volatile = 0x66;
volatile ee_s32 seed4_volatile = ITERATIONS, seed5_volatile = 0;
ee_u32 default_num_contexts = 1;
static CORE_TICKS begin, end;
static volatile unsigned *const marker = (void *)0xf000001c;
static inline unsigned cycles(void)
{
    unsigned n;
    __asm__ volatile("csrr %0,mcycle" : "=r"(n)::"memory");
    return n;
}
void start_time(void)
{
    *marker = 1;
    begin = cycles();
}
void stop_time(void)
{
    end = cycles();
    *marker = 0;
}
CORE_TICKS get_time(void)
{
    return end - begin;
}
secs_ret time_in_secs(CORE_TICKS ticks)
{
    return ticks / 50000000u;
}
void portable_init(core_portable *p, int *argc, char **argv)
{
    (void)argc;
    (void)argv;
    p->portable_id = 1;
}
void portable_fini(core_portable *p)
{
    p->portable_id = 0;
}
static void emit(char c)
{
    *(volatile unsigned *)0xf0000018 = c;
}
int ee_printf(const char *s, ...)
{
    va_list ap;
    va_start(ap, s);
    while (*s) {
        if (*s != '%') {
            emit(*s++);
            continue;
        }
        ++s;
        int width = 0;
        while (*s >= '0' && *s <= '9')
            width = width * 10 + *s++ - '0';
        int wide = *s == 'l';
        if (wide)
            ++s;
        if (*s == 's') {
            const char *t = va_arg(ap, const char *);
            while (*t)
                emit(*t++);
        } else {
            char buf[12];
            int n = 0;
            unsigned radix = *s == 'x' ? 16 : 10;
            unsigned value = wide ? va_arg(ap, unsigned long) : va_arg(ap, unsigned);
            do {
                buf[n++] = "0123456789abcdef"[value % radix];
                value /= radix;
            } while (value);
            while (width-- > n)
                emit('0');
            while (n)
                emit(buf[--n]);
        }
        ++s;
    }
    va_end(ap);
    return 0;
}
