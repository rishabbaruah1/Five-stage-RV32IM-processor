/* Code written to RAM runs correctly after FENCE.I, and replacing it takes
 * effect. The boot loader depends on this. */
#include "test.h"

#define ADDI_A0_A0(immediate) (((uint32_t)(immediate) << 20) | 0x00050513u)
#define RET                   0x00008067u

static volatile uint32_t code[2];

int main(void)
{
    uint32_t (*function)(uint32_t) = (uint32_t (*)(uint32_t))(uintptr_t)code;

    test_begin("code_in_ram");
    code[1] = RET;
    for (uint32_t i = 0; i < 100; i++) {
        code[0] = ADDI_A0_A0(i);
        __asm__ volatile("fence.i" : : : "memory");
        CHECK(function(1000u) == 1000u + i);
    }
    test_pass();
}
