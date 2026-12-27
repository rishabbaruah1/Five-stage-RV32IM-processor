/* Self-test without a host. Prints one line per part, and shows the number of
 * failures on LEDs 0 to 7 with LED 11 lit when finished. The tests in fw/tests
 * are more thorough but need a computer to load them. */
#include <stdbool.h>

#include "csr.h"
#include "print.h"
#include "soc.h"
#include "timer.h"
#include "trap.h"
#include "uart.h"

#define LED_FINISHED (1u << 31)

extern uint32_t __image_end[];

static volatile uint32_t ticks;

static void tick(void)
{
    ticks++;
}

static bool test_memory(void)
{
    volatile uint32_t *const end = (uint32_t *)(RAM_BASE + RAM_SIZE);
    uint32_t bad = 0;
    for (uint32_t invert = 0; invert < 2; invert++) {
        uint32_t mask = invert ? ~0u : 0u;
        for (volatile uint32_t *p = __image_end; p < end; p++) {
            *p = (uint32_t)p ^ mask;
        }
        for (volatile uint32_t *p = __image_end; p < end; p++) {
            bad += *p != ((uint32_t)p ^ mask);
        }
    }
    return bad == 0;
}

static bool test_registers(void)
{
    bool ok = INFO_ID == INFO_ID_VALUE;
    for (uint32_t bit = 1; bit != 0; bit <<= 1) {
        INFO_SCRATCH = bit;
        ok = ok && INFO_SCRATCH == bit;
    }
    return ok;
}

static bool test_uart(void)
{
    bool ok = true;
    uart_flush();
    UART_CTRL |= UART_CTRL_LOOPBACK;
    for (uint32_t value = 0; value < 256; value += 15) {
        uart_put((uint8_t)value);
        ok = uart_get() == value && ok;
    }
    uart_flush();
    UART_CTRL &= ~UART_CTRL_LOOPBACK;
    return ok && uart_take_errors() == 0;
}

static bool test_timer(void)
{
    timer_start_periodic(timer_cycles_from_us(100), tick);
    irq_global_enable();
    timer_delay_us(1050);
    irq_global_disable();
    timer_stop();
    return ticks == 10;
}

static bool test_exceptions(void)
{
    uint32_t value;
    return !probe_read(0, &value) && trap_taken().cause == CAUSE_LOAD_FAULT
        && !probe_write(ROM_BASE, 0) && trap_taken().cause == CAUSE_STORE_FAULT;
}

int main(void)
{
    static const struct {
        const char *name;
        bool (*run)(void);
    } tests[] = {
        {"memory", test_memory},   {"registers", test_registers},   {"uart loopback", test_uart},
        {"timer", test_timer},     {"exceptions", test_exceptions},
    };
    uint32_t failures = 0;

    GPIO_OE = PINS_LEDS;
    uart_init(UART_BAUD);
    print_text("Self-test\n");
    for (uint32_t i = 0; i < sizeof(tests) / sizeof(tests[0]); i++) {
        bool ok = tests[i].run();
        print_text(ok ? "pass " : "FAIL ");
        print_text(tests[i].name);
        print_text("\n");
        failures += !ok;
    }
    print_text(failures ? "Self-test failed\n" : "Self-test passed\n");
    uart_flush();
    GPIO_OUT = LED_FINISHED | failures;
    INFO_TEST = failures ? (failures << 1) | 1u : 1u;
    return 0;
}
