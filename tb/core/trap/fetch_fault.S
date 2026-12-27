/* Jumping to an address without memory traps at the target, not at the jump */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    li   a1, 0x40000000
    la   s7, 1f
    jalr ra, 0(a1)
2:  UNREACHABLE
1:  CHECK(s6, 1)
    li   s6, 0
    CHECK(s2, 1)
    CHECK_REGS(s3, a1)
    CHECK_REGS(s4, a1)
    /* The jump itself completed, so its link register was written. */
    la   a2, 2b
    CHECK_REGS(ra, a2)
    TEST_END
    TRAP_HANDLER
