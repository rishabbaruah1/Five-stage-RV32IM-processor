/* SW: positive and negative offsets */
#include "test_macros.h"

    TEST_BEGIN
    la   a1, data + 4
    li   a2, 0x11223344
    li   a3, 0xEEEEEEEE
    sw   a3, 0(a1)
    sw   a2, 0(a1)
    lw   a0, 0(a1)
    CHECK(a0, 0x11223344)
    li   a3, 0xEEEEEEEE
    sw   a3, 4(a1)
    sw   a2, 4(a1)
    lw   a0, 4(a1)
    CHECK(a0, 0x11223344)
    li   a3, 0xEEEEEEEE
    sw   a3, -4(a1)
    sw   a2, -4(a1)
    lw   a0, -4(a1)
    CHECK(a0, 0x11223344)
    TEST_END

    .data
data:
    .word 0, 0, 0
