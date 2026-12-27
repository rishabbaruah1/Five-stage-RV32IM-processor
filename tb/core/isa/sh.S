/* SH: both halves, and the other half keeps its value */
#include "test_macros.h"

    TEST_BEGIN
    la   a1, data + 4
    li   a2, 0x11223344
    li   a3, 0xEEEEEEEE
    sw   a3, 0(a1)
    sh   a2, 0(a1)
    lw   a0, 0(a1)
    CHECK(a0, 0xEEEE3344)
    li   a3, 0xEEEEEEEE
    sw   a3, 0(a1)
    sh   a2, 2(a1)
    lw   a0, 0(a1)
    CHECK(a0, 0x3344EEEE)
    li   a3, 0xEEEEEEEE
    sw   a3, -4(a1)
    sh   a2, -2(a1)
    lw   a0, -4(a1)
    CHECK(a0, 0x3344EEEE)
    TEST_END

    .data
data:
    .word 0, 0, 0
