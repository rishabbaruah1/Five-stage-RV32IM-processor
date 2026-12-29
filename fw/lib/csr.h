/* Access to the machine-mode control registers. */
#ifndef CSR_H
#define CSR_H

#include <stdint.h>

/* clang-format off */
#define csr_read(csr) ({                                      \
    uint32_t csr_value;                                       \
    __asm__ volatile("csrr %0, " #csr : "=r"(csr_value));     \
    csr_value; })
#define csr_write(csr, value) \
    __asm__ volatile("csrw " #csr ", %0" : : "rK"((uint32_t)(value)) : "memory")
#define csr_set(csr, bits) \
    __asm__ volatile("csrs " #csr ", %0" : : "rK"((uint32_t)(bits)) : "memory")
#define csr_clear(csr, bits) \
    __asm__ volatile("csrc " #csr ", %0" : : "rK"((uint32_t)(bits)) : "memory")
/* clang-format on */

#define MSTATUS_MIE  (1u << 3)
#define MIP_SOFTWARE (1u << 3)
#define MIP_TIMER    (1u << 7)
#define MIP_EXTERNAL (1u << 11)

#define MCAUSE_INTERRUPT       (1u << 31)
#define CAUSE_FETCH_MISALIGNED 0u
#define CAUSE_FETCH_FAULT      1u
#define CAUSE_ILLEGAL          2u
#define CAUSE_BREAKPOINT       3u
#define CAUSE_LOAD_MISALIGNED  4u
#define CAUSE_LOAD_FAULT       5u
#define CAUSE_STORE_MISALIGNED 6u
#define CAUSE_STORE_FAULT      7u
#define CAUSE_ECALL            11u

static inline void wait_for_interrupt(void)
{
    __asm__ volatile("wfi" : : : "memory");
}

/* Ends the program (start.S): back to the boot loader if switch 7 is on, otherwise
 * stop. Returning from main does the same. */
void __attribute__((noreturn)) program_end(void);

#endif
