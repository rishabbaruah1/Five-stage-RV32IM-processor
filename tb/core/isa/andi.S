/* ANDI: the immediate is sign-extended */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RI(andi, 0xFF00FF00, -241, 0xFF00FF00)
    TEST_RI(andi, 0x12345678, 0x0FF, 0x00000078)
    TEST_RI(andi, 0xFFFFFFFF, -2048, 0xFFFFF800)
    TEST_END
