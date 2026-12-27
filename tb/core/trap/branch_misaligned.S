/* A branch to a misaligned target traps only if it is taken */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    li   a0, 1
1:  .word 0x00051363            /* bne a0, zero, .+6 */
    la   a1, 1b + 6
    CHECK(s6, 1)
    li   s6, 0
    CHECK(s2, 0)
    CHECK_REGS(s4, a1)
    .word 0x00050363            /* beq a0, zero, .+6: not taken */
    CHECK(s6, 0)
    TEST_END
    TRAP_HANDLER
