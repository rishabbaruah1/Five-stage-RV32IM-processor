/* Counts in binary on LEDs 0 to 7, driven by the timer interrupt. */
#include "csr.h"
#include "soc.h"
#include "timer.h"
#include "trap.h"

#define TICK_US 125000u

static void tick(void)
{
    GPIO_OUT = (GPIO_OUT & ~PINS_LEDS_LOW) | ((GPIO_OUT + 1u) & PINS_LEDS_LOW);
}

int main(void)
{
    GPIO_OE = PINS_LEDS;
    timer_start_periodic(timer_cycles_from_us(TICK_US), tick);
    irq_global_enable();
    for (;;) {
        wait_for_interrupt();
    }
}
