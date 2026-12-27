/* SRA: the sign bit is shifted in */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RR(sra, 0x80000000, 31, 0xFFFFFFFF)
    TEST_RR(sra, 0x89ABCDEF, 4, 0xF89ABCDE)
    TEST_RR(sra, 0x7FFFFFFF, 4, 0x07FFFFFF)
    TEST_RR(sra, 0x89ABCDEF, 0xFFFFFFE4, 0xF89ABCDE)
    TEST_RR_REGS(sra, 0x80000000, 31, 0xFFFFFFFF)
    TEST_END
