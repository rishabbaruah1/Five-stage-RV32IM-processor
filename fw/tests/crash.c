/* An unexpected exception prints a report. The testbench checks the text, so
 * this program never reports a pass itself. */
#include "print.h"
#include "soc.h"
#include "uart.h"

int main(void)
{
    uart_init(UART_BAUD);
    print_text("before");
    REG32(ROM_BASE + 0x1000u) = 0;  /* unmapped */
    print_text("after");
    return 0;
}
