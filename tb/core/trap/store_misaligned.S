/* Misaligned stores trap with the address in mtval and leave memory unchanged */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    la   a1, data
    li   a0, -1
1:  sw   a0, 1(a1)
    la   a2, data + 1
    CHECK_REGS(s4, a2)
    CHECK(s2, 6)
    la   a2, 1b
    CHECK_REGS(s3, a2)
2:  sh   a0, 3(a1)
    CHECK(s2, 6)
    CHECK(s6, 2)
    lw   a0, 0(a1)
    CHECK(a0, 0x11223344)
    lw   a0, 4(a1)
    CHECK(a0, 0x55667788)
    TEST_END
    TRAP_HANDLER

    .data
    .balign 4
data:
    .word 0x11223344, 0x55667788
