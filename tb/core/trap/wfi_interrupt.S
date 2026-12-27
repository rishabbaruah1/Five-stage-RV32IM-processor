/* WFI waits for the interrupt, and the handler returns to the next instruction */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    ENABLE_INTERRUPTS(IRQ_TIMER)
    csrr a2, mcycle
    li   a0, (200 << 16) | IRQ_TIMER
    sw   a0, 0xC(s0)
    wfi
1:  csrr a3, mcycle
    CHECK_TRAP(CAUSE_TIMER, 1b, 0)
    sub  a3, a3, a2
    sltiu a0, a3, 200
    CHECK(a0, 0)
    TEST_END
    TRAP_HANDLER
