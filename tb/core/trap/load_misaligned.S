/* Misaligned loads trap with the address in mtval and keep the destination */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    la   a1, data
    li   a0, 0x600D
1:  lw   a0, 2(a1)
    la   a2, data + 2
    CHECK_REGS(s4, a2)
    CHECK(s2, 4)
2:  lh   a0, 1(a1)
    la   a2, data + 1
    CHECK_REGS(s4, a2)
    la   a2, 2b
    CHECK_REGS(s3, a2)
3:  lhu  a0, 3(a1)
    CHECK(s2, 4)
    CHECK(s6, 3)
    CHECK(a0, 0x600D)
    TEST_END
    TRAP_HANDLER

    .data
    .balign 4
data:
    .word 0x11223344, 0x55667788
