#include "test.h"

#include "csr.h"
#include "print.h"
#include "soc.h"
#include "trap.h"
#include "uart.h"

#define TEST_PASSED 1u

static const char *test_name;
static uint32_t checks;

static void __attribute__((noreturn)) stop(uint32_t result)
{
    print_text("\n");
    uart_flush();
    INFO_SCRATCH = checks;  /* the simulator adds these to its own count */
    INFO_TEST = result;
    for (;;) {
        wait_for_interrupt();
    }
}

static void print_result(const char *verdict)
{
    /* A test may leave the UART in any mode. */
    irq_global_disable();
    uart_init(UART_BAUD);
    print_text(verdict);
    print_text(test_name);
}

void test_begin(const char *name)
{
    test_name = name;
    checks = 0;
    uart_init(UART_BAUD);
}

void test_check(bool passed, uint32_t line)
{
    checks++;
    if (!passed) {
        print_result("FAIL ");
        print_text(" line=");
        print_decimal(line);
        stop((line << 1) | 1u);
    }
}

void test_pass(void)
{
    print_result("PASS ");
    print_text(" checks=");
    print_decimal(checks);
    stop(TEST_PASSED);
}

uint32_t test_random(uint32_t *state)
{
    *state ^= *state << 13;
    *state ^= *state >> 17;
    *state ^= *state << 5;
    return *state;
}
