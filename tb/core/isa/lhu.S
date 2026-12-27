/* LHU: both halves, zero extension, negative offsets */
#include "test_macros.h"

    TEST_BEGIN
    la   a1, data + 4
    lhu  a0, 0(a1)
    CHECK(a0, 0xCDEF)
    lhu  a0, 2(a1)
    CHECK(a0, 0x89AB)
    lhu  a0, -4(a1)
    CHECK(a0, 0xFF01)
    lhu  a0, -2(a1)
    CHECK(a0, 0x7F80)
    /* The loaded value is used by the next instruction. */
    lhu  a0, 0(a1)
    addi a0, a0, 1
    addi a0, a0, -1
    CHECK(a0, 0xCDEF)
    lhu  a1, 0(a1)
    CHECK(a1, 0xCDEF)
    TEST_END

    .data
data:
    .word 0x7F80FF01, 0x89ABCDEF, 0x00000080
