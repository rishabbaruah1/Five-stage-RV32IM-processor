/* EBREAK traps with its own address in mepc */
#include "test_macros.h"

    TRAP_TEST_BEGIN
1:  ebreak
    CHECK_TRAP(3, 1b, 0)
    TEST_END
    TRAP_HANDLER
