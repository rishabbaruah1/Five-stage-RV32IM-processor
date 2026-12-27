/* BNE */
#include "test_macros.h"

    TEST_BEGIN
    TEST_TAKEN(bne, 0, 1)
    TEST_TAKEN(bne, -1, 1)
    TEST_TAKEN(bne, 0x7FFFFFFF, 0x80000000)
    TEST_NOT_TAKEN(bne, 0, 0)
    TEST_NOT_TAKEN(bne, -1, -1)
    TEST_NOT_TAKEN(bne, 0x80000000, 0x80000000)
    TEST_END
