/* LW: positive and negative offsets */
#include "test_macros.h"

    TEST_BEGIN
    la   a1, data + 4
    lw   a0, 0(a1)
    CHECK(a0, 0x89ABCDEF)
    lw   a0, -4(a1)
    CHECK(a0, 0x7F80FF01)
    lw   a0, 4(a1)
    CHECK(a0, 0x80)
    /* The loaded value is used by the next instruction. */
    lw   a0, 0(a1)
    addi a0, a0, 1
    addi a0, a0, -1
    CHECK(a0, 0x89ABCDEF)
    lw   a1, 0(a1)
    CHECK(a1, 0x89ABCDEF)
    TEST_END

    .data
data:
    .word 0x7F80FF01, 0x89ABCDEF, 0x00000080
