/* Short program for the pipeline animation in docs/media. It adds 3 + 2 + 1 in a
 * loop, stores the sum and loads it again. Not part of the regression. */
#include "test_macros.h"

    TEST_BEGIN
    la   s1, sum
    li   a0, 0
    li   a1, 3
loop:
    add  a0, a0, a1
    addi a1, a1, -1
    bnez a1, loop
    sw   a0, 0(s1)
    lw   a2, 0(s1)
    addi a2, a2, 1
    CHECK(a2, 7)
    TEST_END

    .data
sum:
    .word 0
