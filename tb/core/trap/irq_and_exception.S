/* An interrupt pending at a faulting instruction is taken first, then the exception */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    li   a0, IRQ_EXTERNAL
    csrw mie, a0
    sw   a0, 8(s0)
    la   t0, first_handler
    csrw mtvec, t0
    csrsi mstatus, MSTATUS_MIE
1:  ecall
    CHECK(s9, CAUSE_EXTERNAL)
    CHECK_REGS(s10, s3)
    CHECK_TRAP(11, 1b, 0)
    j    done
    .balign 4
first_handler:
    csrr s9, mcause
    csrr s10, mepc
    sw   zero, 8(s0)
    la   t0, trap_handler
    csrw mtvec, t0
    mret
done:
    TEST_END
    TRAP_HANDLER
