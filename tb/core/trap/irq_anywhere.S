/* Interrupts at every point of a loop with branches, loads and stores never change its result */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    ENABLE_INTERRUPTS(IRQ_EXTERNAL)
    li   s10, 1
1:  slli a0, s10, 16
    li   t0, IRQ_EXTERNAL
    or   a0, a0, t0
    sw   a0, 0xC(s0)
    /* Sum 1 to 10 through memory. */
    la   a1, data
    sw   zero, 0(a1)
    li   a2, 10
2:  lw   a3, 0(a1)
    add  a3, a3, a2
    sw   a3, 0(a1)
    addi a2, a2, -1
    bnez a2, 2b
    lw   a3, 0(a1)
    CHECK(a3, 55)
3:  beqz s6, 3b
    CHECK(s6, 1)
    li   s6, 0
    addi s10, s10, 1
    li   t0, 120
    bne  s10, t0, 1b
    TEST_END
    TRAP_HANDLER

    .data
    .balign 4
data:
    .word 0
