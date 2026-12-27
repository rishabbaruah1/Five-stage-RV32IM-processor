/* Jumps to a misaligned target trap on the jump and do not write the link register */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    li   ra, 0x600D
1:  .word 0x006000EF            /* jal ra, .+6 */
    la   a1, 1b + 6
    CHECK(s6, 1)
    CHECK_REGS(s4, a1)
    li   s6, 0
    CHECK(s2, 0)
    la   a1, 1b
    CHECK_REGS(s3, a1)
    CHECK(ra, 0x600D)
    la   a1, 3f
2:  jalr ra, 2(a1)
    addi a1, a1, 2
    CHECK_REGS(s4, a1)
    CHECK(s2, 0)
    CHECK(ra, 0x600D)
    li   s6, 0
    j    3f
    .balign 4
3:  CHECK(s6, 0)
    TEST_END
    TRAP_HANDLER
