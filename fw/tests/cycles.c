/* Each instruction type takes the number of cycles given in
 * docs/architecture.md, measured with mcycle on the complete system. */
#include "csr.h"
#include "soc.h"
#include "test.h"

#define REPEAT    32u
#define STRING(x) #x
#define EXPAND(x) STRING(x)

/* Cycles for REPEAT copies of `code`, without the cost of reading mcycle. */
/* clang-format off */
#define MEASURE(code, address) ({                                    \
    uint32_t start, end;                                             \
    __asm__ volatile(                                                \
        ".balign 4            \n"                                    \
        "csrr %0, mcycle      \n"                                    \
        ".rept 32             \n" code "\n .endr \n"                 \
        "csrr %1, mcycle      \n"                                    \
        : "=&r"(start), "=&r"(end) : "r"(address) : "t0", "memory"); \
    end - start - 1u; })
/* clang-format on */

int main(void)
{
    static volatile uint32_t word;

    test_begin("cycles");
    CHECK(MEASURE("addi t0, t0, 1", 0) == REPEAT * 1u);
    CHECK(MEASURE("csrr t0, mscratch", 0) == REPEAT * 1u);
    CHECK(MEASURE("bne zero, zero, .", 0) == REPEAT * 1u);
    CHECK(MEASURE("beq zero, zero, .+4", 0) == REPEAT * 2u);
    CHECK(MEASURE("jal t0, .+4", 0) == REPEAT * 2u);
    CHECK(MEASURE("lw t0, 0(%2)", &word) == REPEAT * 2u);
    CHECK(MEASURE("sw t0, 0(%2)", &word) == REPEAT * 2u);
    CHECK(MEASURE("lw t0, 0(%2)", ROM_BASE) == REPEAT * 2u);
    CHECK(MEASURE("lw t0, 0(%2)", INFO_BASE) == REPEAT * 4u);
    CHECK(MEASURE("sw zero, 0(%2)", INFO_BASE) == REPEAT * 4u);

    uint32_t instructions = csr_read(minstret);
    __asm__ volatile(".rept 100\n nop\n .endr");
    CHECK(csr_read(minstret) - instructions >= 100u);
    test_pass();
}
