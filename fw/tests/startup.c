/* The startup code prepares .data, .bss, the stack and the trap stack, also when
 * the program is started a second time without being loaded again. */
#include "csr.h"
#include "soc.h"
#include "test.h"

extern uint32_t __data_start[], __data_end[], __data_load[], __bss_start[], __bss_end[];
extern uint32_t __stack_top[], __trap_stack_top[];
void _start(void);

/* The deepest word of the stack area survives the restart. Its initial content is
 * unknown, so a marker value tells the two runs apart. */
#define RUN_MARKER REG32(RAM_BASE)
#define SECOND_RUN 0x5EC04D12u

static volatile uint32_t initialized[3] = {0x11111111u, 0x22222222u, 0x33333333u};
static volatile uint8_t initialized_byte = 0xA5;
static volatile uint32_t zeroed[64];

int main(void)
{
    uint32_t sp;
    __asm__ volatile("mv %0, sp" : "=r"(sp));

    test_begin("startup");
    CHECK(sp % 16 == 0);
    CHECK((uint32_t)__stack_top - sp < 256);
    CHECK(csr_read(mscratch) == (uint32_t)__trap_stack_top);
    CHECK(((uint32_t)__trap_stack_top) % 16 == 0);
    CHECK(!(csr_read(mstatus) & MSTATUS_MIE));
    CHECK(csr_read(mie) == 0);
    CHECK(&__data_start[0] >= &__data_load[__data_end - __data_start]);  /* no overlap */

    CHECK(initialized[0] == 0x11111111u);
    CHECK(initialized[1] == 0x22222222u);
    CHECK(initialized[2] == 0x33333333u);
    CHECK(initialized_byte == 0xA5);
    for (uint32_t i = 0; i < 64; i++) {
        CHECK(zeroed[i] == 0);
    }

    if (RUN_MARKER != SECOND_RUN) {
        RUN_MARKER = SECOND_RUN;
        for (uint32_t i = 0; i < 3; i++) {
            initialized[i] = 0xDEADDEADu;
        }
        initialized_byte = 0;
        for (uint32_t i = 0; i < 64; i++) {
            zeroed[i] = 0xDEADDEADu;
        }
        csr_set(mie, MIP_TIMER);
        _start();
    }
    RUN_MARKER = 0;
    test_pass();
}
