/* Illegal encodings trap with the instruction in mtval and change nothing */
#include "test_macros.h"

    TRAP_TEST_BEGIN
    li   a0, 0x600D
1:  .word 0x00000000
    CHECK_TRAP(2, 1b, 0)
2:  .word 0xFFFFFFFF
    CHECK_TRAP(2, 2b, 0xFFFFFFFF)
3:  .word 0x02B50533            /* mul a0, a0, a1: M is not implemented */
    CHECK_TRAP(2, 3b, 0x02B50533)
4:  .word 0x00003503            /* ld a0, 0(zero): RV64 only */
    CHECK_TRAP(2, 4b, 0x00003503)
    CHECK(a0, 0x600D)
    TEST_END
    TRAP_HANDLER
