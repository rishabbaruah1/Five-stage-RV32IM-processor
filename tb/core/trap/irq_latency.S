/* AC-13: at most 8 cycles from pending to the first handler instruction, for each interrupt */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    csrsi mstatus, MSTATUS_MIE
    li   s10, 1
1:  slli a0, s10, 16
    li   t0, IRQ_EXTERNAL
    or   a0, a0, t0
    csrw mie, t0
    sw   a0, 0xC(s0)
2:  addi a1, a1, 1
    addi a1, a1, 1
    addi a1, a1, 1
    beqz s6, 2b
    CHECK(s6, 1)
    CHECK(s2, CAUSE_EXTERNAL)
    li   s6, 0
    addi s10, s10, 1
    li   t0, 20
    bne  s10, t0, 1b
    li   s10, 1
1:  slli a0, s10, 16
    li   t0, IRQ_SOFTWARE
    or   a0, a0, t0
    csrw mie, t0
    sw   a0, 0xC(s0)
2:  addi a1, a1, 1
    addi a1, a1, 1
    addi a1, a1, 1
    beqz s6, 2b
    CHECK(s6, 1)
    CHECK(s2, CAUSE_SOFTWARE)
    li   s6, 0
    addi s10, s10, 1
    li   t0, 20
    bne  s10, t0, 1b
    li   s10, 1
1:  slli a0, s10, 16
    li   t0, IRQ_TIMER
    or   a0, a0, t0
    csrw mie, t0
    sw   a0, 0xC(s0)
2:  addi a1, a1, 1
    addi a1, a1, 1
    addi a1, a1, 1
    beqz s6, 2b
    CHECK(s6, 1)
    CHECK(s2, CAUSE_TIMER)
    li   s6, 0
    addi s10, s10, 1
    li   t0, 20
    bne  s10, t0, 1b
    lw   a0, 0x14(s0)
    sltiu a1, a0, 9
    CHECK(a1, 1)
    sltu a1, zero, a0           /* zero would mean that nothing was measured */
    CHECK(a1, 1)
    TEST_END
    TRAP_HANDLER
