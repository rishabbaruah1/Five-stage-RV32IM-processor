#include "test_macros.h"
    TEST_BEGIN
    TEST_RR(div,-7,3,-2)
    TEST_RR(rem,-7,3,-1)
    TEST_RR(div,0x80000000,-1,0x80000000)
    TEST_RR(rem,0x80000000,-1,0)
    TEST_RR(div,9,0,-1)
    TEST_RR(rem,-7,0,-7)
    TEST_RR(divu,-1,2,0x7fffffff)
    TEST_RR(remu,-1,2,1)
    TEST_RR(mulhsu,-1,-1,-1)
    TEST_RR(mulhu,-1,-1,0xfffffffe)
    TEST_RR(mulh,-1,-1,0)
    li a0,33
    li a1,11
    div a0,a0,a1
    mul a1,a0,a1
    rem a2,a1,a0
    CHECK(a1,33)
    CHECK(a2,0)
    csrr a0,misa
    CHECK(a0,0x40001100)
    TEST_END
