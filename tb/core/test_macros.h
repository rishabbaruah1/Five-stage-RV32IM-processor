/* Macros for self-checking assembly tests. See core_tb.sv for the registers.
 *
 * Reserved: gp holds the number of the current check, s0 the register base,
 * t6 the expected value. a0 to a2 hold results and operands. */

#define TEST_BEGIN              \
    .section .text.start;       \
    .globl _start;              \
_start:                         \
    li   s0, 0xF0000000;        \
    li   gp, 0

#define TEST_END                \
    li   t0, 1;                 \
    sw   t0, 0(s0);             \
1:  j    1b;                    \
fail:                           \
    slli gp, gp, 1;             \
    ori  gp, gp, 1;             \
    sw   gp, 0(s0);             \
2:  j    2b

/* Compare a register with a constant and count the comparison. */
#define CHECK(reg, want)        \
    addi gp, gp, 1;             \
    li   t6, want;              \
    bne  reg, t6, fail;         \
    sw   zero, 4(s0)

/* Reaching this point is a failure. */
#define UNREACHABLE             \
    addi gp, gp, 1;             \
    j    fail

/* Register-register instruction */
#define TEST_RR(op, a, b, want) \
    li   a1, a;                 \
    li   a2, b;                 \
    li   a0, 0x5EED5EED;        \
    op   a0, a1, a2;            \
    CHECK(a0, want)

/* Destination equal to each source, then x0 as the destination */
#define TEST_RR_REGS(op, a, b, want) \
    li   a1, a;                 \
    li   a2, b;                 \
    op   a1, a1, a2;            \
    CHECK(a1, want);            \
    li   a1, a;                 \
    op   a2, a1, a2;            \
    CHECK(a2, want);            \
    op   zero, a1, a1;          \
    CHECK(zero, 0)

/* Register-immediate instruction */
#define TEST_RI(op, a, imm, want) \
    li   a1, a;                 \
    li   a0, 0x5EED5EED;        \
    op   a0, a1, imm;           \
    CHECK(a0, want);            \
    op   a1, a1, imm;           \
    CHECK(a1, want)

/* Branch that must be taken, forwards and backwards */
#define TEST_TAKEN(op, a, b)    \
    li   a1, a;                 \
    li   a2, b;                 \
    li   a0, 0;                 \
    j    11f;                   \
10: ori  a0, a0, 2;             \
    j    12f;                   \
11: op   a1, a2, 13f;           \
    UNREACHABLE;                \
13: ori  a0, a0, 1;             \
    op   a1, a2, 10b;           \
    UNREACHABLE;                \
12: CHECK(a0, 3)

#define TEST_NOT_TAKEN(op, a, b) \
    li   a1, a;                 \
    li   a2, b;                 \
    li   a0, 0;                 \
    op   a1, a2, 14f;           \
    li   a0, 1;                 \
14: CHECK(a0, 1)
