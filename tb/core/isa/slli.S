/* SLLI: smallest and largest shift amounts */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RI(slli, 1, 31, 0x80000000)
    TEST_RI(slli, 0x89ABCDEF, 0, 0x89ABCDEF)
    TEST_RI(slli, 0x89ABCDEF, 12, 0xBCDEF000)
    TEST_END
