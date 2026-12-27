/* SLL: shift amounts, including bits above bit 4 that must be ignored */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RR(sll, 0x00000001, 31, 0x80000000)
    TEST_RR(sll, 0x89ABCDEF, 4, 0x9ABCDEF0)
    TEST_RR(sll, 0x89ABCDEF, 0, 0x89ABCDEF)
    TEST_RR(sll, 0x89ABCDEF, 0xFFFFFFE4, 0x9ABCDEF0)
    TEST_RR_REGS(sll, 0x00000001, 31, 0x80000000)
    TEST_END
