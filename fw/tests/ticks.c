/* The periodic timer interrupt keeps its period without drift, and the delay
 * function waits for the requested time. */
#include "csr.h"
#include "test.h"
#include "timer.h"
#include "trap.h"

#define PERIOD    2000u
#define TICKS     50u
#define MAX_DELAY 200u  /* cycles from the deadline to the handler's first read */

static volatile uint32_t ticks;
static volatile uint64_t tick_time[TICKS];

static void tick(void)
{
    if (ticks < TICKS) {
        tick_time[ticks] = timer_now();
    }
    ticks++;
}

int main(void)
{
    test_begin("ticks");
    uint64_t before = timer_now();
    timer_start_periodic(PERIOD, tick);
    uint64_t after = timer_now();
    irq_global_enable();
    while (ticks < TICKS) {
        wait_for_interrupt();
    }
    timer_stop();

    for (uint32_t i = 0; i < TICKS; i++) {
        uint32_t since_start = (i + 1u) * PERIOD;
        CHECK(tick_time[i] >= before + since_start);
        CHECK(tick_time[i] <= after + since_start + MAX_DELAY);
    }

    uint32_t stopped_at = ticks;
    timer_delay_us(100);
    CHECK(ticks == stopped_at);

    for (uint32_t us = 100; us <= 10000; us *= 10) {
        uint64_t start = timer_now();
        timer_delay_us(us);
        uint32_t cycles = (uint32_t)(timer_now() - start);
        CHECK(cycles >= timer_cycles_from_us(us));
        CHECK(cycles <= timer_cycles_from_us(us) + MAX_DELAY);
    }
    test_pass();
}
