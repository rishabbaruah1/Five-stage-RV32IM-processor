/* WFI stops the processor until an interrupt, with interrupts globally enabled
 * (the handler runs) and disabled (execution continues in line). */
#include "csr.h"
#include "soc.h"
#include "test.h"
#include "timer.h"
#include "trap.h"

#define SLEEP_CYCLES 5000u
#define MAX_AWAKE    300u  /* instructions around one sleep */

static volatile uint32_t timer_calls, software_calls;

static void timer_handler(void)
{
    timer_set_deadline(UINT64_MAX);
    timer_calls++;
}

static void software_handler(void)
{
    TIMER_MSIP = 0;
    software_calls++;
}

int main(void)
{
    test_begin("sleep");
    irq_set_handler(IRQ_TIMER, timer_handler);
    irq_set_handler(IRQ_SOFTWARE, software_handler);

    for (uint32_t enabled = 0; enabled < 2; enabled++) {
        uint32_t calls_before = timer_calls;
        if (enabled) {
            irq_global_enable();
        }
        uint32_t cycles = csr_read(mcycle);
        uint32_t instructions = csr_read(minstret);
        timer_set_deadline(timer_now() + SLEEP_CYCLES);
        wait_for_interrupt();
        cycles = csr_read(mcycle) - cycles;
        instructions = csr_read(minstret) - instructions;
        CHECK(cycles >= SLEEP_CYCLES);
        CHECK(instructions < MAX_AWAKE);
        CHECK(timer_calls == calls_before + enabled);
        timer_set_deadline(UINT64_MAX);
    }

    for (uint32_t i = 1; i <= 10; i++) {
        TIMER_MSIP = 1;
        CHECK(software_calls == i);  /* taken before the next instruction */
    }
    test_pass();
}
