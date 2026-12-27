/* LBU: every lane, zero extension, negative offsets */
#include "test_macros.h"

    TEST_BEGIN
    la   a1, data + 4
    lbu  a0, 0(a1)
    CHECK(a0, 0xEF)
    lbu  a0, 1(a1)
    CHECK(a0, 0xCD)
    lbu  a0, 2(a1)
    CHECK(a0, 0xAB)
    lbu  a0, 3(a1)
    CHECK(a0, 0x89)
    lbu  a0, -4(a1)
    CHECK(a0, 1)
    lbu  a0, -2(a1)
    CHECK(a0, 0x80)
    lbu  a0, 4(a1)
    CHECK(a0, 0x80)
    /* The loaded value is used by the next instruction. */
    lbu  a0, 0(a1)
    addi a0, a0, 1
    addi a0, a0, -1
    CHECK(a0, 0xEF)
    lbu  a1, 0(a1)
    CHECK(a1, 0xEF)
    TEST_END

    .data
data:
    .word 0x7F80FF01, 0x89ABCDEF, 0x00000080
