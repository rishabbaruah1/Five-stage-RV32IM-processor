/* SRL: zeros are shifted in */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RR(srl, 0x80000000, 31, 1)
    TEST_RR(srl, 0x89ABCDEF, 4, 0x089ABCDE)
    TEST_RR(srl, 0x89ABCDEF, 0, 0x89ABCDEF)
    TEST_RR(srl, 0x89ABCDEF, 0xFFFFFFE4, 0x089ABCDE)
    TEST_RR_REGS(srl, 0x80000000, 31, 1)
    TEST_END
