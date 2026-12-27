/* SRLI: zeros are shifted in */
#include "test_macros.h"

    TEST_BEGIN
    TEST_RI(srli, 0x80000000, 31, 1)
    TEST_RI(srli, 0x89ABCDEF, 0, 0x89ABCDEF)
    TEST_RI(srli, 0x89ABCDEF, 12, 0x00089ABC)
    TEST_END
