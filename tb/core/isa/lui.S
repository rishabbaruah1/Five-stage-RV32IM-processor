/* LUI: upper 20 bits, lower 12 bits zero */
#include "test_macros.h"

    TEST_BEGIN
    lui  a0, 0xFFFFF
    CHECK(a0, 0xFFFFF000)
    lui  a0, 0x12345
    CHECK(a0, 0x12345000)
    lui  a0, 0
    CHECK(a0, 0)
    lui  zero, 0xABCDE
    CHECK(zero, 0)
    TEST_END
