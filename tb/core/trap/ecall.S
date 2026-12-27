/* ECALL traps as a machine-mode call */
#include "test_macros.h"

    TRAP_TEST_BEGIN
1:  ecall
    CHECK_TRAP(11, 1b, 0)
    TEST_END
    TRAP_HANDLER
