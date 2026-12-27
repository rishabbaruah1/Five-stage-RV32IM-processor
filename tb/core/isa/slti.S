/* SLTI: signed comparison with a sign-extended immediate */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RI(slti, -1, 0, 1)
    TEST_RI(slti, 0, -1, 0)
    TEST_RI(slti, -2049, -2048, 1)
    TEST_RI(slti, 0x80000000, 0x7FF, 1)
    TEST_RI(slti, 5, 5, 0)
    TEST_END
