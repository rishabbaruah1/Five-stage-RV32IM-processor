/* Illegal accesses to every region of the memory map raise the documented
 * exception, and the program continues afterwards. */
#include "csr.h"
#include "soc.h"
#include "test.h"
#include "trap.h"

static void check_trap(uint32_t cause, uint32_t value, uint32_t line)
{
    struct trap_record trap = trap_taken();
    test_check(trap.taken, line);
    test_check(trap.cause == cause, line);
    test_check(trap.value == value, line);
}
#define CHECK_TRAP(cause, value) check_trap((cause), (value), __LINE__)

int main(void)
{
    /* First and last word of every hole next to a region, and slot 5. */
    static const uint32_t unmapped[] = {
        0x00000000u, 0x00000FFCu, 0x00002000u, 0x01FFFFFCu, 0x02010000u, 0x0FFFFFFCu,
        0x10004000u, 0x10010000u, 0x7FFFFFFCu, 0x80010000u, 0xFFFFFFFCu,
    };
    static const uint32_t undefined[] = {
        UART_BASE + 0x10, GPIO_BASE + 0x20, INTC_BASE + 0x08, INFO_BASE + 0x10, TIMER_BASE + 0x04,
    };
    uint32_t value;

    test_begin("faults");
    for (uint32_t i = 0; i < sizeof(unmapped) / sizeof(unmapped[0]); i++) {
        CHECK(!probe_read(unmapped[i], &value));
        CHECK_TRAP(CAUSE_LOAD_FAULT, unmapped[i]);
        CHECK(!probe_write(unmapped[i], 0));
        CHECK_TRAP(CAUSE_STORE_FAULT, unmapped[i]);
    }
    for (uint32_t i = 0; i < sizeof(undefined) / sizeof(undefined[0]); i++) {
        CHECK(!probe_read(undefined[i], &value));
        CHECK_TRAP(CAUSE_LOAD_FAULT, undefined[i]);
    }

    CHECK(probe_read(ROM_BASE, &value));
    CHECK(!probe_write(ROM_BASE, ~value));
    CHECK_TRAP(CAUSE_STORE_FAULT, ROM_BASE);
    CHECK(REG32(ROM_BASE) == value);

    INFO_SCRATCH = 0x12345678u;
    trap_expect();
    *(volatile uint8_t *)(INFO_BASE + 0x08) = 0;
    CHECK_TRAP(CAUSE_STORE_FAULT, INFO_BASE + 0x08);
    trap_expect();
    (void)*(volatile uint16_t *)(INFO_BASE + 0x0A);
    CHECK_TRAP(CAUSE_LOAD_FAULT, INFO_BASE + 0x0A);
    CHECK(INFO_SCRATCH == 0x12345678u);

    /* The compiler assumes aligned pointers, so these need explicit code. */
    trap_expect();
    __asm__ volatile("lw %0, 2(%1)" : "=r"(value) : "r"(RAM_BASE) : "memory");
    CHECK_TRAP(CAUSE_LOAD_MISALIGNED, RAM_BASE + 2);
    trap_expect();
    __asm__ volatile("sh zero, 1(%0)" : : "r"(RAM_BASE) : "memory");
    CHECK_TRAP(CAUSE_STORE_MISALIGNED, RAM_BASE + 1);

    trap_expect();
    __asm__ volatile("ecall");
    CHECK_TRAP(CAUSE_ECALL, 0);
    trap_expect();
    __asm__ volatile("ebreak");
    CHECK_TRAP(CAUSE_BREAKPOINT, 0);
    trap_expect();
    __asm__ volatile("csrrs t0, 0x123, zero" : : : "t0");  /* no such register */
    CHECK_TRAP(CAUSE_ILLEGAL, 0x123022F3u);
    test_pass();
}
