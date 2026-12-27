/* Software interrupt: cause, return address, and interrupts off in the handler */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    ENABLE_INTERRUPTS(IRQ_SOFTWARE)
    li   a0, IRQ_SOFTWARE
    sw   a0, 8(s0)
1:  nop
    CHECK_TRAP(CAUSE_SOFTWARE, 1b, 0)
    CHECK(s5, 0x1880)
    csrr a0, mip
    CHECK(a0, 0)
    TEST_END
    TRAP_HANDLER
