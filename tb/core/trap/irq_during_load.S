/* A load in progress completes exactly once before the interrupt is taken */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    ENABLE_INTERRUPTS(IRQ_TIMER)
    li   s9, 0                  /* expected counter value */
    li   s10, 1                 /* interrupt delay in cycles */
1:  slli a0, s10, 16
    ori  a0, a0, IRQ_TIMER
    sw   a0, 0xC(s0)
    /* Each read returns the next number, so a repeated or lost read shows. */
    lw   a1, 0x10(s0)
    CHECK_REGS(a1, s9)
    addi s9, s9, 1
    lw   a1, 0x10(s0)
    CHECK_REGS(a1, s9)
    addi s9, s9, 1
    lw   a1, 0x10(s0)
    CHECK_REGS(a1, s9)
    addi s9, s9, 1
2:  beqz s6, 2b
    li   s6, 0
    addi s10, s10, 1
    li   t0, 30
    bne  s10, t0, 1b
    TEST_END
    TRAP_HANDLER
