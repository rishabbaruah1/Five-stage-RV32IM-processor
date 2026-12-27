/* A load that gets a bus error traps and keeps the destination */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    li   a1, 0x40000000
    li   a0, 0x600D
1:  lw   a0, 4(a1)
    CHECK_TRAP(5, 1b, 0x40000004)
2:  lbu  a0, 3(a1)
    CHECK_TRAP(5, 2b, 0x40000003)
    CHECK(a0, 0x600D)
    TEST_END
    TRAP_HANDLER
