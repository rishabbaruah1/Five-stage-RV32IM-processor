/* Reports button presses and releases. A state change counts only after the pin
 * has been stable for STABLE_SAMPLES samples, which filters contact bounce. */
#include "csr.h"
#include "print.h"
#include "soc.h"
#include "timer.h"
#include "trap.h"
#include "uart.h"

#define SAMPLE_US      5000u
#define STABLE_SAMPLES 4u
#define BUTTONS        4u
#define FIRST_BUTTON   16u

static const char *const names[BUTTONS] = {"up", "left", "right", "down"};
static volatile uint32_t stable_pins;  /* debounced state, same bits as GPIO_IN */

static void sample(void)
{
    static uint32_t unstable_samples[BUTTONS];
    uint32_t changed = (GPIO_IN ^ stable_pins) & PINS_BUTTONS;

    for (uint32_t i = 0; i < BUTTONS; i++) {
        uint32_t pin = 1u << (FIRST_BUTTON + i);
        if (!(changed & pin)) {
            unstable_samples[i] = 0;
        } else if (++unstable_samples[i] == STABLE_SAMPLES) {
            unstable_samples[i] = 0;
            stable_pins ^= pin;
        }
    }
}

int main(void)
{
    uint32_t reported = 0;

    uart_init(UART_BAUD);
    print_text("Press a button\n");
    GPIO_OE = PINS_LEDS;
    timer_start_periodic(timer_cycles_from_us(SAMPLE_US), sample);
    irq_global_enable();
    for (;;) {
        uint32_t pins = stable_pins;
        for (uint32_t i = 0; i < BUTTONS; i++) {
            uint32_t pin = 1u << (FIRST_BUTTON + i);
            if ((pins ^ reported) & pin) {
                print_text(names[i]);
                print_text((pins & pin) ? " pressed\n" : " released\n");
            }
        }
        reported = pins;
        GPIO_OUT = (pins & PINS_BUTTONS) << (LEDS_HIGH_SHIFT - FIRST_BUTTON);
        wait_for_interrupt();
    }
}
