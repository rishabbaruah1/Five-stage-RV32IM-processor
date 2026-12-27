/* SLT: signed comparison, including overflowing differences */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RR(slt, -1, 1, 1)
    TEST_RR(slt, 1, -1, 0)
    TEST_RR(slt, 7, 7, 0)
    TEST_RR(slt, 0x80000000, 0x7FFFFFFF, 1)
    TEST_RR(slt, 0x7FFFFFFF, 0x80000000, 0)
    TEST_RR_REGS(slt, -1, 1, 1)
    TEST_END
