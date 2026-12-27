/* Unknown and read-only CSRs trap; reading a read-only CSR does not */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    li   a0, 0x600D
    li   a1, -1
1:  csrr a0, 0x7C0              /* not implemented */
    CHECK_TRAP(2, 1b, 0x7C002573)
2:  csrw mhartid, a1
    CHECK_TRAP(2, 2b, 0xF1459073)
3:  csrrs a0, mvendorid, a1
    CHECK_TRAP(2, 3b, 0xF115A573)
4:  csrr a0, cycle              /* user counters are not implemented */
    CHECK_TRAP(2, 4b, 0xC0002573)
    CHECK(a0, 0x600D)
    csrr a0, mhartid
    CHECK(a0, 0)
    csrrs a0, mvendorid, zero   /* reads only, so it is legal */
    CHECK(a0, 0)
    CHECK(s6, 0)
    TEST_END
    TRAP_HANDLER
