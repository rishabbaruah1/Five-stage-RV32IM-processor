/* ORI: the immediate is sign-extended */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RI(ori, 0x00FF0F00, -241, 0xFFFFFF0F)
    TEST_RI(ori, 0x12345600, 0x078, 0x12345678)
    TEST_RI(ori, 0, -2048, 0xFFFFF800)
    TEST_END
