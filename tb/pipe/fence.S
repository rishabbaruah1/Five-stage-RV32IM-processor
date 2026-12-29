#include "test_macros.h"
    TEST_BEGIN
    li a0,0
    call patch
    CHECK(a0,1)
    la a1,patch
    li a2,0x00700513
    sw a2,0(a1)
    fence.i
    call patch
    CHECK(a0,7)
    TEST_END
patch:
    li a0,1
    ret
