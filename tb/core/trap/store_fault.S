/* A store that gets a bus error traps */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    li   a1, 0x40000000
1:  sw   a1, 8(a1)
    CHECK_TRAP(7, 1b, 0x40000008)
2:  sb   a1, 1(a1)
    CHECK_TRAP(7, 2b, 0x40000001)
    TEST_END
    TRAP_HANDLER
