/* BGE: signed */
#include "test_macros.h"

    TEST_BEGIN
    TEST_TAKEN(bge, 1, -1)
    TEST_TAKEN(bge, 2, 2)
    TEST_TAKEN(bge, 0x7FFFFFFF, 0x80000000)
    TEST_NOT_TAKEN(bge, -1, 1)
    TEST_NOT_TAKEN(bge, 1, 2)
    TEST_NOT_TAKEN(bge, 0x80000000, 0x7FFFFFFF)
    TEST_END
