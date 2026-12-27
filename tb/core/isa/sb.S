/* SB: every lane, and the other lanes keep their value */
#include "test_macros.h"

    TEST_BEGIN
    la   a1, data + 4
    li   a2, 0x11223344
    li   a3, 0xEEEEEEEE
    sw   a3, 0(a1)
    sb   a2, 0(a1)
    lw   a0, 0(a1)
    CHECK(a0, 0xEEEEEE44)
    li   a3, 0xEEEEEEEE
    sw   a3, 0(a1)
    sb   a2, 1(a1)
    lw   a0, 0(a1)
    CHECK(a0, 0xEEEE44EE)
    li   a3, 0xEEEEEEEE
    sw   a3, 0(a1)
    sb   a2, 2(a1)
    lw   a0, 0(a1)
    CHECK(a0, 0xEE44EEEE)
    li   a3, 0xEEEEEEEE
    sw   a3, 0(a1)
    sb   a2, 3(a1)
    lw   a0, 0(a1)
    CHECK(a0, 0x44EEEEEE)
    li   a3, 0xEEEEEEEE
    sw   a3, -4(a1)
    sb   a2, -4(a1)
    lw   a0, -4(a1)
    CHECK(a0, 0xEEEEEE44)
    TEST_END

    .data
data:
    .word 0, 0, 0
