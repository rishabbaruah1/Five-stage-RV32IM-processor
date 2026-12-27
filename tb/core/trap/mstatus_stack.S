/* Trap entry and MRET save and restore the interrupt enable */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    csrsi mstatus, MSTATUS_MIE
    csrr a0, mstatus
    andi a0, a0, 0x88
    CHECK(a0, 0x08)
    ecall
    CHECK(s5, 0x1880)           /* in the handler: MIE = 0, MPIE = old MIE = 1 */
    csrr a0, mstatus
    CHECK(a0, 0x1888)           /* after MRET: MIE = MPIE, MPIE = 1 */
    csrci mstatus, MSTATUS_MIE
    ecall
    CHECK(s5, 0x1800)
    csrr a0, mstatus
    CHECK(a0, 0x1880)
    TEST_END
    TRAP_HANDLER
