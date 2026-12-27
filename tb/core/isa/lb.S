/* LB: every lane, sign extension, negative offsets */
#include "test_macros.h"

    TEST_BEGIN
    la   a1, data + 4
    lb   a0, 0(a1)
    CHECK(a0, 0xFFFFFFEF)
    lb   a0, 1(a1)
    CHECK(a0, 0xFFFFFFCD)
    lb   a0, 2(a1)
    CHECK(a0, 0xFFFFFFAB)
    lb   a0, 3(a1)
    CHECK(a0, 0xFFFFFF89)
    lb   a0, -4(a1)
    CHECK(a0, 1)
    lb   a0, -1(a1)
    CHECK(a0, 0x7F)
    lb   a0, 4(a1)
    CHECK(a0, 0xFFFFFF80)
    /* The loaded value is used by the next instruction. */
    lb   a0, 0(a1)
    addi a0, a0, 1
    addi a0, a0, -1
    CHECK(a0, 0xFFFFFFEF)
    lb   a1, 0(a1)
    CHECK(a1, 0xFFFFFFEF)
    TEST_END

    .data
data:
    .word 0x7F80FF01, 0x89ABCDEF, 0x00000080
