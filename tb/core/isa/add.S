/* ADD: carries, overflow and sign changes */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RR(add, 0x12345678, 0x11111111, 0x23456789)
    TEST_RR(add, 0xFFFFFFFF, 1, 0)
    TEST_RR(add, 0x7FFFFFFF, 1, 0x80000000)
    TEST_RR(add, -5, 3, -2)
    TEST_RR(add, 0, 0, 0)
    TEST_RR_REGS(add, 0x12345678, 0x11111111, 0x23456789)
    TEST_END
