/* SLTIU: the immediate is sign-extended, then compared as unsigned */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RI(sltiu, 1, -1, 1)
    TEST_RI(sltiu, 0xFFFFFFFF, -1, 0)
    TEST_RI(sltiu, 0, 1, 1)
    TEST_RI(sltiu, 0xFFFFF7FF, -2048, 1)
    TEST_RI(sltiu, 5, 5, 0)
    TEST_END
