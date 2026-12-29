/* A stack that grows past the bottom of the RAM raises a store fault, and the
 * trap handler still works because it has its own stack. */
#include "csr.h"
#include "soc.h"
#include "test.h"
#include "trap.h"

static volatile uint32_t guard[4] = {0xCAFE0001u, 0xCAFE0002u, 0xCAFE0003u, 0xCAFE0004u};

/* Pushes 16-byte frames until one lies below the RAM. Returns its address. */
static uint32_t overflow_stack(void)
{
    uint32_t address;
    /* clang-format off */
    __asm__ volatile(
        "   mv   t0, sp         \n"
        "1: addi sp, sp, -16    \n"
        "   sw   sp, 0(sp)      \n"
        "   bgeu sp, %1, 1b     \n"
        "   mv   %0, sp         \n"
        "   mv   sp, t0         \n"
        : "=&r"(address) : "r"(RAM_BASE) : "t0", "memory");
    /* clang-format on */
    return address;
}

int main(void)
{
    test_begin("stack_overflow");
    trap_expect();
    uint32_t address = overflow_stack();
    struct trap_record trap = trap_taken();

    CHECK(address == RAM_BASE - 16u);
    CHECK(trap.taken);
    CHECK(trap.cause == CAUSE_STORE_FAULT);
    CHECK(trap.value == address);
    CHECK(REG32(RAM_BASE) == RAM_BASE); /* the last frame that fits was written */
    for (uint32_t i = 0; i < 4; i++) {
        CHECK(guard[i] == 0xCAFE0001u + i);
    }
    test_pass();
}
