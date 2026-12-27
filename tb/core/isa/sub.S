/* SUB: borrows, overflow and sign changes */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RR(sub, 10, 3, 7)
    TEST_RR(sub, 3, 10, -7)
    TEST_RR(sub, 0x80000000, 1, 0x7FFFFFFF)
    TEST_RR(sub, 0, 0x80000000, 0x80000000)
    TEST_RR(sub, 0xCAFEF00D, 0xCAFEF00D, 0)
    TEST_RR_REGS(sub, 10, 3, 7)
    TEST_END
