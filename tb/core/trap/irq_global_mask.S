/* No interrupt is taken while mstatus.MIE is 0 */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    li   a0, IRQ_EXTERNAL
    csrw mie, a0
    sw   a0, 8(s0)
    nop
    nop
    csrr a1, mip
    CHECK(a1, IRQ_EXTERNAL)
    CHECK(s6, 0)
    csrsi mstatus, MSTATUS_MIE
1:  nop
    CHECK_TRAP(CAUSE_EXTERNAL, 1b, 0)
    TEST_END
    TRAP_HANDLER
