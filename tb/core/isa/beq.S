/* BEQ */
#include "test_macros.h"

    TEST_BEGIN
    TEST_TAKEN(beq, 0, 0)
    TEST_TAKEN(beq, -1, -1)
    TEST_TAKEN(beq, 0x80000000, 0x80000000)
    TEST_NOT_TAKEN(beq, 0, 1)
    TEST_NOT_TAKEN(beq, -1, 1)
    TEST_NOT_TAKEN(beq, 0x7FFFFFFF, 0x80000000)
    TEST_END
