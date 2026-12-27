/* Prints the hardware identification once. */
#include "print.h"
#include "soc.h"
#include "uart.h"

int main(void)
{
    uart_init(UART_BAUD);
    print_text("Hello from RV32I\nClock: ");
    print_decimal(INFO_CLK_HZ);
    print_text(" Hz\n");
    uart_flush();
    return 0;
}
