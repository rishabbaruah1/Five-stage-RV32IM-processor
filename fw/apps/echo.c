/* Returns every received byte. After a second of silence it reports how many
 * bytes it returned and which errors the UART saw, for the soak test. */
#include "csr.h"
#include "print.h"
#include "soc.h"
#include "timer.h"
#include "trap.h"
#include "uart.h"

#define SILENCE_US 1000000u

int main(void)
{
    uint32_t count = 0;
    uint32_t silence = timer_cycles_from_us(SILENCE_US);
    uint32_t last_byte_time = 0;

    uart_init(UART_BAUD);
    print_text("Echo\n");
    uart_flush();
    uart_buffered_init();
    irq_global_enable();
    for (;;) {
        uint8_t byte;
        if (uart_buffered_get(&byte)) {
            while (!uart_buffered_put(byte)) {
            }
            count++;
            last_byte_time = TIMER_MTIME_LO;
        } else if (count != 0 && TIMER_MTIME_LO - last_byte_time > silence) {
            uint32_t errors = uart_take_errors();
            print_text("\nechoed=");
            print_decimal(count);
            print_text(" dropped=");
            print_decimal(uart_buffered_dropped());
            print_text(" uart_errors=");
            print_hex(errors);
            print_text("\n");
            count = 0;
        }
    }
}
