/* With several interrupts pending, external comes before software, before timer */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    li   a0, IRQ_EXTERNAL | IRQ_SOFTWARE | IRQ_TIMER
    sw   a0, 8(s0)
    ENABLE_INTERRUPTS(IRQ_EXTERNAL | IRQ_SOFTWARE | IRQ_TIMER)
    nop
    CHECK(s2, CAUSE_EXTERNAL)
    csrci mstatus, MSTATUS_MIE
    li   a0, IRQ_SOFTWARE | IRQ_TIMER
    sw   a0, 8(s0)
    csrr a1, mip
    CHECK(a1, IRQ_SOFTWARE | IRQ_TIMER)
    csrsi mstatus, MSTATUS_MIE
    nop
    CHECK(s2, CAUSE_SOFTWARE)
    li   a0, IRQ_TIMER
    sw   a0, 8(s0)
    nop
    CHECK(s2, CAUSE_TIMER)
    CHECK(s6, 3)
    TEST_END
    TRAP_HANDLER
