/* JAL: forwards, backwards, link address, and x0 as the link register */
#include "test_macros.h"

    TEST_BEGIN
    li   a1, 0
    jal  a0, 2f
1:  UNREACHABLE
2:  la   a2, 1b
    sub  a0, a0, a2
    CHECK(a0, 0)
    j    4f
3:  addi a1, a1, 1
    j    5f
4:  jal  zero, 3b
    UNREACHABLE
5:  CHECK(a1, 1)
    CHECK(zero, 0)
    /* The instruction after a taken jump is fetched and must be discarded. */
    li   a1, 7
    jal  a0, 6f
    li   a1, 8
6:  CHECK(a1, 7)
    TEST_END
