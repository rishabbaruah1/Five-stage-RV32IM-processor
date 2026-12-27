/* XORI: the immediate is sign-extended */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RI(xori, 0x00FF0F00, -241, 0xFF00F00F)
    TEST_RI(xori, 0x12345678, -1, 0xEDCBA987)
    TEST_RI(xori, 0x00000F0F, 0x0F0, 0x00000FFF)
    TEST_END
