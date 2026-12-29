#include "test_macros.h"
    TEST_BEGIN
    li t2,0x80004000
    li a0,9
    addi a0,a0,1
    add a0,a0,a0
    sw a0,0(t2)
    lw a1,0(t2)
    add a2,a1,a0
    CHECK(a2,40)
    lw a1,0(t2)
    bne a1,a0,fail_path
    beq a1,a0,skip
fail_path:
    sw zero,0(t2)
    UNREACHABLE
skip:
    lw a1,0(t2)
    CHECK(a1,20)
    li t3,0x55
    sb t3,1(t2)
    lw a1,0(t2)
    CHECK(a1,0x5514)
    li t4,-1
    sw t4,256(t2)
    lw a2,256(t2)
    lw a1,0(t2)
    CHECK(a2,-1)
    CHECK(a1,0x5514)
    csrw mscratch,a1
    csrr t4,mscratch
    sub a0,t4,a1
    CHECK(a0,0)
    TEST_END
