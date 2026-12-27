/* Timer, software and UART interrupts overlap for a while. None is lost. */
#include "soc.h"
#include "test.h"
#include "timer.h"
#include "trap.h"
#include "uart.h"

#define FAST_BAUD 1000000u
#define PERIOD    1500u   /* odd relation to the 500-cycle byte time */
#define BYTES     600u

static volatile uint32_t ticks, software_calls;

static void tick(void)
{
    ticks++;
    TIMER_MSIP = 1;  /* raises the software interrupt from inside a handler */
}

static void software_handler(void)
{
    TIMER_MSIP = 0;
    software_calls++;
}

int main(void)
{
    uint32_t sent = 0, received = 0;
    uint8_t byte;

    test_begin("interrupts");
    uart_init(FAST_BAUD);
    UART_CTRL |= UART_CTRL_LOOPBACK;
    uart_buffered_init();
    irq_set_handler(IRQ_SOFTWARE, software_handler);
    uint64_t start = timer_now();
    timer_start_periodic(PERIOD, tick);
    irq_global_enable();
    while (received < BYTES) {
        if (sent < BYTES && uart_buffered_put((uint8_t)sent)) {
            sent++;
        }
        if (uart_buffered_get(&byte)) {
            CHECK(byte == (uint8_t)received);
            received++;
        }
    }
    timer_stop();
    uint32_t elapsed = (uint32_t)(timer_now() - start);

    CHECK(ticks >= elapsed / PERIOD - 1u && ticks <= elapsed / PERIOD);
    CHECK(software_calls == ticks);
    CHECK(uart_buffered_dropped() == 0);
    CHECK(uart_take_errors() == 0);
    test_pass();
}
