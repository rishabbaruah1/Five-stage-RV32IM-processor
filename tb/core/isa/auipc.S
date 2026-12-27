/* AUIPC: adds the upper immediate to its own address */
#include "test_macros.h"

    TEST_BEGIN
1:  auipc a0, 0
    la   a1, 1b
    sub  a0, a0, a1
    CHECK(a0, 0)
2:  auipc a0, 0x12345
    la   a1, 2b
    sub  a0, a0, a1
    CHECK(a0, 0x12345000)
3:  auipc a0, 0xFFFFF
    la   a1, 3b
    sub  a0, a0, a1
    CHECK(a0, 0xFFFFF000)
    TEST_END
