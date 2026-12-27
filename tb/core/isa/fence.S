/* FENCE: memory order is already strict, so it must have no effect */
#include "test_macros.h"

    TEST_BEGIN
    la   a1, data
    li   a2, 0x600DF00D
    sw   a2, 0(a1)
    fence
    lw   a0, 0(a1)
    fence rw, w
    CHECK(a0, 0x600DF00D)
    li   a0, 5
    fence.tso
    CHECK(a0, 5)
    TEST_END

    .data
data:
    .word 0
