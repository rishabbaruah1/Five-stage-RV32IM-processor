/* BLTU: unsigned */
#include "test_macros.h"

    TEST_BEGIN
    TEST_TAKEN(bltu, 1, -1)
    TEST_TAKEN(bltu, 1, 2)
    TEST_TAKEN(bltu, 0x7FFFFFFF, 0x80000000)
    TEST_NOT_TAKEN(bltu, -1, 1)
    TEST_NOT_TAKEN(bltu, 2, 2)
    TEST_NOT_TAKEN(bltu, 0x80000000, 0x7FFFFFFF)
    TEST_END
