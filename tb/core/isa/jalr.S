/* JALR: offset, link address, cleared bit 0, and the same register as source and link */
#include "test_macros.h"

    TEST_BEGIN
    la   a1, 2f
    jalr a0, 0(a1)
1:  UNREACHABLE
2:  la   a2, 1b
    sub  a0, a0, a2
    CHECK(a0, 0)
    la   a1, 3f + 8
    jalr a0, -8(a1)
    UNREACHABLE
3:  la   a1, 4f + 1
    jalr a0, 0(a1)
    UNREACHABLE
4:  auipc a1, 0                 /* memory ignores bit 0, so read the PC itself */
    andi a1, a1, 3
    CHECK(a1, 0)
    la   a1, 6f
    jalr a1, 0(a1)
5:  UNREACHABLE
6:  la   a2, 5b
    sub  a1, a1, a2
    CHECK(a1, 0)
    TEST_END
