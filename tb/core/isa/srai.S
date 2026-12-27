/* SRAI: the sign bit is shifted in */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RI(srai, 0x80000000, 31, 0xFFFFFFFF)
    TEST_RI(srai, 0x89ABCDEF, 0, 0x89ABCDEF)
    TEST_RI(srai, 0x89ABCDEF, 12, 0xFFF89ABC)
    TEST_RI(srai, 0x40000000, 30, 1)
    TEST_END
