#include "uart.h"

#include "soc.h"

void uart_init(uint32_t baud)
{
    uart_flush();
    UART_CTRL = 0;
    UART_BAUDDIV = (INFO_CLK_HZ + baud / 2) / baud;
    UART_CTRL = UART_CTRL_TX_ENABLE | UART_CTRL_RX_ENABLE;
    /* Forget bytes and errors from an earlier program. */
    uint8_t byte;
    while (uart_try_get(&byte)) {
    }
    uart_take_errors();
}

void uart_put(uint8_t byte)
{
    while (UART_STATUS & UART_STATUS_TX_FULL) {
    }
    UART_DATA = byte;
}

bool uart_try_get(uint8_t *byte)
{
    uint32_t data = UART_DATA;
    *byte = (uint8_t)data;
    return !(data & UART_DATA_EMPTY);
}

uint8_t uart_get(void)
{
    uint8_t byte;
    while (!uart_try_get(&byte)) {
    }
    return byte;
}

void uart_flush(void)
{
    /* A disabled transmitter would never become idle. */
    while ((UART_CTRL & UART_CTRL_TX_ENABLE) && !(UART_STATUS & UART_STATUS_TX_IDLE)) {
    }
}

uint32_t uart_take_errors(void)
{
    uint32_t errors = UART_STATUS & UART_STATUS_ERRORS;
    UART_STATUS = errors;
    return errors;
}
