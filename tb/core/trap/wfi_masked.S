/* With mstatus.MIE = 0, WFI still wakes for an enabled interrupt but does not trap */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    li   a0, IRQ_TIMER
    csrw mie, a0
    csrr a2, mcycle
    li   a0, (100 << 16) | IRQ_TIMER
    sw   a0, 0xC(s0)
    wfi
    csrr a3, mcycle
    CHECK(s6, 0)
    sub  a3, a3, a2
    sltiu a0, a3, 100
    CHECK(a0, 0)
    csrr a0, mip
    CHECK(a0, IRQ_TIMER)
    TEST_END
    TRAP_HANDLER
