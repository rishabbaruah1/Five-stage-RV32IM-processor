/* Interactive memory and register access over the UART. */
#include <stdbool.h>

#include "csr.h"
#include "print.h"
#include "soc.h"
#include "timer.h"
#include "trap.h"
#include "uart.h"

#define LINE_SIZE      64u
#define WORDS_PER_LINE 4u
#define MAX_READ_WORDS 256u
#define KEY_BACKSPACE  0x08u
#define KEY_DELETE     0x7Fu

static void read_line(char *line)
{
    uint32_t length = 0;
    for (;;) {
        uint8_t key = uart_get();
        if (key == '\r' || key == '\n') {
            break;
        }
        if (key == KEY_BACKSPACE || key == KEY_DELETE) {
            if (length != 0) {
                length--;
                print_text("\b \b");
            }
        } else if (key >= ' ' && length < LINE_SIZE - 1u) {
            line[length++] = (char)key;
            uart_put(key);
        }
    }
    line[length] = '\0';
    print_text("\n");
}

/* Reads a hexadecimal number and moves *text behind it. */
static bool parse_hex(const char **text, uint32_t *value)
{
    uint32_t digits = 0;
    *value = 0;
    while (**text == ' ') {
        (*text)++;
    }
    for (;; (*text)++, digits++) {
        char c = **text;
        uint32_t digit;
        if (c >= '0' && c <= '9') {
            digit = (uint32_t)(c - '0');
        } else if (c >= 'a' && c <= 'f') {
            digit = (uint32_t)(c - 'a') + 10u;
        } else if (c >= 'A' && c <= 'F') {
            digit = (uint32_t)(c - 'A') + 10u;
        } else {
            return digits != 0 && digits <= 8u;
        }
        *value = (*value << 4) | digit;
    }
}

static void print_fault(void)
{
    struct trap_record fault = trap_taken();
    print_text("fault cause=");
    print_decimal(fault.cause);
    print_text(" address=");
    print_hex(fault.value);
    print_text("\n");
}

static void command_read(const char *arguments)
{
    uint32_t address, count;
    if (!parse_hex(&arguments, &address)) {
        print_text("usage: r ADDRESS [COUNT]\n");
        return;
    }
    if (!parse_hex(&arguments, &count) || count == 0) {
        count = 1;
    } else if (count > MAX_READ_WORDS) {
        count = MAX_READ_WORDS;
    }
    for (uint32_t i = 0; i < count; i++, address += 4) {
        uint32_t value;
        if (!probe_read(address, &value)) {
            print_fault();
            return;
        }
        if (i % WORDS_PER_LINE == 0) {
            print_hex(address);
            print_text(":");
        }
        print_text(" ");
        print_hex(value);
        if (i % WORDS_PER_LINE == WORDS_PER_LINE - 1u || i == count - 1u) {
            print_text("\n");
        }
    }
}

static void command_write(const char *arguments)
{
    uint32_t address, value;
    if (!parse_hex(&arguments, &address) || !parse_hex(&arguments, &value)) {
        print_text("usage: w ADDRESS VALUE\n");
    } else if (!probe_write(address, value)) {
        print_fault();
    }
}

/* One short line: the host uses its round trip to measure the board's clock. */
static void command_time(void)
{
    uint64_t now = timer_now();
    print_hex((uint32_t)(now >> 32));
    print_hex((uint32_t)now);
    print_text("\n");
}

static void command_info(void)
{
    print_text("id=");
    print_hex(INFO_ID);
    print_text(" clk_hz=");
    print_decimal(INFO_CLK_HZ);
    print_text(" mcycle=");
    print_hex(csr_read(mcycle));
    print_text(" minstret=");
    print_hex(csr_read(minstret));
    print_text(" uart_errors=");
    print_hex(uart_take_errors());
    print_text("\n");
}

int main(void)
{
    char line[LINE_SIZE];

    GPIO_OE = PINS_LEDS;
    uart_init(UART_BAUD);
    print_text("\nrv32-soc monitor, h for help\n");
    for (;;) {
        print_text("> ");
        read_line(line);
        switch (line[0]) {
        case '\0':
            break;
        case 'r':
            command_read(&line[1]);
            break;
        case 'w':
            command_write(&line[1]);
            break;
        case 't':
            command_time();
            break;
        case 'i':
            command_info();
            break;
        case 'q':
            uart_flush();
            return 0;
        default:
            print_text("r ADDRESS [COUNT]  read words\n"
                       "w ADDRESS VALUE    write a word\n"
                       "t                  timer value\n"
                       "i                  system information\n"
                       "q                  quit to the boot loader\n"
                       "All numbers are hexadecimal.\n");
            break;
        }
    }
}
