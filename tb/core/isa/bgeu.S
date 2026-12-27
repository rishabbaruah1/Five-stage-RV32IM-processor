/* BGEU: unsigned */
#include "test_macros.h"

    TEST_BEGIN
    TEST_TAKEN(bgeu, -1, 1)
    TEST_TAKEN(bgeu, 2, 2)
    TEST_TAKEN(bgeu, 0x80000000, 0x7FFFFFFF)
    TEST_NOT_TAKEN(bgeu, 1, -1)
    TEST_NOT_TAKEN(bgeu, 1, 2)
    TEST_NOT_TAKEN(bgeu, 0x7FFFFFFF, 0x80000000)
    TEST_END
