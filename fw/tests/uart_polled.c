/* The polled driver returns all byte values through the internal loopback, and
 * detects an overrun. */
#include "soc.h"
#include "test.h"
#include "uart.h"

#define FAST_BAUD 1000000u

int main(void)
{
    test_begin("uart_polled");
    CHECK(UART_BAUDDIV == (INFO_CLK_HZ + UART_BAUD / 2) / UART_BAUD);
    uart_init(FAST_BAUD);
    UART_CTRL |= UART_CTRL_LOOPBACK;

    uint8_t byte;
    CHECK(!uart_try_get(&byte));
    for (uint32_t value = 0; value < 256; value++) {
        uart_put((uint8_t)value);
        CHECK(uart_get() == value);
    }
    CHECK(uart_take_errors() == 0);

    for (uint32_t i = 0; i < UART_FIFO_DEPTH + 1u; i++) {
        uart_put((uint8_t)i);
    }
    uart_flush();
    CHECK(uart_take_errors() == UART_STATUS_OVERRUN);
    CHECK(uart_take_errors() == 0);
    for (uint32_t i = 0; i < UART_FIFO_DEPTH; i++) {
        CHECK(uart_try_get(&byte) && byte == i);
    }
    CHECK(!uart_try_get(&byte));
    test_pass();
}
