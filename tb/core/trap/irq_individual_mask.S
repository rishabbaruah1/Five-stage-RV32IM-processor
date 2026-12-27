/* An interrupt whose mie bit is 0 stays pending while others are taken */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    ENABLE_INTERRUPTS(IRQ_TIMER)
    li   a0, IRQ_EXTERNAL
    sw   a0, 8(s0)
    nop
    nop
    CHECK(s6, 0)
    li   a0, IRQ_EXTERNAL | IRQ_TIMER
    sw   a0, 8(s0)
    nop
    CHECK(s6, 1)
    CHECK(s2, CAUSE_TIMER)
    TEST_END
    TRAP_HANDLER
