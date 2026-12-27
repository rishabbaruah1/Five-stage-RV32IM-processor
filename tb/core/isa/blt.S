/* BLT: signed */
#include "test_macros.h"

    TEST_BEGIN
    TEST_TAKEN(blt, -1, 1)
    TEST_TAKEN(blt, 1, 2)
    TEST_TAKEN(blt, 0x80000000, 0x7FFFFFFF)
    TEST_NOT_TAKEN(blt, 1, -1)
    TEST_NOT_TAKEN(blt, 2, 2)
    TEST_NOT_TAKEN(blt, 0x7FFFFFFF, 0x80000000)
    TEST_END
