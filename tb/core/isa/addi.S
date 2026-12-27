/* ADDI: both immediate limits and overflow */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RI(addi, 0, 0x7FF, 0x7FF)
    TEST_RI(addi, 0, -2048, 0xFFFFF800)
    TEST_RI(addi, 0x7FFFFFFF, 1, 0x80000000)
    TEST_RI(addi, 5, -6, -1)
    TEST_END
