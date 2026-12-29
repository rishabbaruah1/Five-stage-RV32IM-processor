/* A timer interrupt at a changing point in a computation never alters its
 * result, so the trap entry code preserves every register it uses. */
#include "soc.h"
#include "test.h"
#include "timer.h"
#include "trap.h"

#define ROUNDS 200u

static volatile uint32_t interrupts;

static void handler(void)
{
    timer_set_deadline(UINT64_MAX);
    interrupts++;
}

/* Loads all registers with known values, spins, and mixes every register into
 * one result. gp and tp are not used by this firmware's ABI. */
static uint32_t __attribute__((noinline)) use_all_registers(uint32_t seed)
{
    uint32_t result;
    __asm__ volatile(
        "mv   a0, %1       \n"
        ".irp reg, "
        "ra,t0,t1,t2,s1,a1,a2,a3,a4,a5,a6,a7,s2,s3,s4,s5,s6,s7,s8,s9,s10,s11,t3,t4,t5,t6\n"
        "slli \\reg, a0, 1 \n"
        "xor  a0, a0, \\reg\n"
        "addi a0, a0, 0x135\n"
        ".endr             \n"
        ".irp reg, "
        "ra,t0,t1,t2,s1,a1,a2,a3,a4,a5,a6,a7,s2,s3,s4,s5,s6,s7,s8,s9,s10,s11,t3,t4,t5,t6\n"
        "add  a0, a0, \\reg\n"
        "slli a0, a0, 1    \n"
        "xor  a0, a0, \\reg\n"
        ".endr             \n"
        "mv   %0, a0       \n"
        : "=r"(result)
        : "r"(seed)
        : "ra", "t0", "t1", "t2", "s1", "a0", "a1", "a2", "a3", "a4", "a5", "a6", "a7", "s2", "s3",
          "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s11", "t3", "t4", "t5", "t6");
    return result;
}

int main(void)
{
    test_begin("registers");
    irq_set_handler(IRQ_TIMER, handler);
    for (uint32_t round = 0; round < ROUNDS; round++) {
        uint32_t want = use_all_registers(round);
        timer_set_deadline(timer_now() + 40 + round); /* lands inside the next call */
        irq_global_enable();
        uint32_t got = use_all_registers(round);
        while (interrupts != round + 1) {
        }
        irq_global_disable();
        CHECK(got == want);
    }
    test_pass();
}
