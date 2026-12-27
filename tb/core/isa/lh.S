/* LH: both halves, sign extension, negative offsets */
#include "test_macros.h"

    TEST_BEGIN
    la   a1, data + 4
    lh   a0, 0(a1)
    CHECK(a0, 0xFFFFCDEF)
    lh   a0, 2(a1)
    CHECK(a0, 0xFFFF89AB)
    lh   a0, -4(a1)
    CHECK(a0, 0xFFFFFF01)
    lh   a0, -2(a1)
    CHECK(a0, 0x7F80)
    lh   a0, 4(a1)
    CHECK(a0, 0x80)
    /* The loaded value is used by the next instruction. */
    lh   a0, 0(a1)
    addi a0, a0, 1
    addi a0, a0, -1
    CHECK(a0, 0xFFFFCDEF)
    lh   a1, 0(a1)
    CHECK(a1, 0xFFFFCDEF)
    TEST_END

    .data
data:
    .word 0x7F80FF01, 0x89ABCDEF, 0x00000080
