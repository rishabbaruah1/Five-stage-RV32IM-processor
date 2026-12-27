#include "timer.h"

#include "soc.h"
#include "trap.h"

static uint64_t next_deadline;
static uint32_t tick_period;
static void (*tick_handler)(void);

uint64_t timer_now(void)
{
    uint32_t high, low;
    do {
        high = TIMER_MTIME_HI;
        low = TIMER_MTIME_LO;
    } while (high != TIMER_MTIME_HI);  /* the low half rolled over in between */
    return ((uint64_t)high << 32) | low;
}

void timer_set_deadline(uint64_t deadline)
{
    /* No intermediate value may be earlier than both the old and new deadline. */
    TIMER_MTIMECMP_LO = 0xFFFFFFFFu;
    TIMER_MTIMECMP_HI = (uint32_t)(deadline >> 32);
    TIMER_MTIMECMP_LO = (uint32_t)deadline;
}

uint32_t timer_cycles_from_us(uint32_t us)
{
    /* Split into 10 ms units and the rest, so that nothing exceeds 32 bits. */
    uint32_t clk_hz = INFO_CLK_HZ;
    return (clk_hz / 100u) * (us / 10000u) + (clk_hz / 1000u) * (us % 10000u) / 1000u;
}

void timer_delay_us(uint32_t us)
{
    /* Read first, so that the conversion counts as part of the delay. */
    uint64_t start = timer_now();
    uint64_t end = start + timer_cycles_from_us(us);
    while (timer_now() < end) {
    }
}

static void timer_handler(void)
{
    next_deadline += tick_period;
    timer_set_deadline(next_deadline);
    tick_handler();
}

void timer_start_periodic(uint32_t period, void (*tick)(void))
{
    timer_stop();
    tick_period = period;
    tick_handler = tick;
    next_deadline = timer_now() + period;
    timer_set_deadline(next_deadline);
    irq_set_handler(IRQ_TIMER, timer_handler);
}

void timer_stop(void)
{
    irq_set_handler(IRQ_TIMER, 0);
    timer_set_deadline(UINT64_MAX);
}
