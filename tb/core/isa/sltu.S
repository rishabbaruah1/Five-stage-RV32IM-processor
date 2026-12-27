/* SLTU: unsigned comparison */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RR(sltu, 1, 0xFFFFFFFF, 1)
    TEST_RR(sltu, 0xFFFFFFFF, 1, 0)
    TEST_RR(sltu, 7, 7, 0)
    TEST_RR(sltu, 0x7FFFFFFF, 0x80000000, 1)
    TEST_RR(sltu, 0x80000000, 0x7FFFFFFF, 0)
    TEST_RR_REGS(sltu, 1, 0xFFFFFFFF, 1)
    TEST_END
