/* The interrupt-driven driver moves 1,000 bytes through the loopback while the
 * main program is busy, and reports bytes it had to drop. */
#include "soc.h"
#include "test.h"
#include "trap.h"
#include "uart.h"

#define FAST_BAUD 1000000u
#define BYTES     1000u

int main(void)
{
    uint32_t sent = 0, received = 0;
    uint32_t tx_state = 1, rx_state = 1;
    uint8_t byte;

    test_begin("uart_interrupt");
    uart_init(FAST_BAUD);
    UART_CTRL |= UART_CTRL_LOOPBACK;
    uart_buffered_init();
    irq_global_enable();

    uint8_t next = (uint8_t)test_random(&tx_state);
    while (received < BYTES) {
        if (sent < BYTES && uart_buffered_put(next)) {
            sent++;
            next = (uint8_t)test_random(&tx_state);
        }
        if (uart_buffered_get(&byte)) {
            CHECK(byte == (uint8_t)test_random(&rx_state));
            received++;
        }
    }
    CHECK(uart_buffered_dropped() == 0);
    CHECK(uart_take_errors() == 0);

    /* The receive buffer holds one byte less than its size. */
    for (sent = 0; sent < UART_BUFFER_SIZE + 9u;) {
        if (uart_buffered_put((uint8_t)sent)) {
            sent++;
        }
    }
    while (uart_buffered_dropped() < 10u) {
    }
    for (uint32_t i = 0; i < UART_BUFFER_SIZE - 1u; i++) {
        CHECK(uart_buffered_get(&byte) && byte == (uint8_t)i);
    }
    CHECK(!uart_buffered_get(&byte));
    test_pass();
}
