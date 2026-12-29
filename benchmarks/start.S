.section .text.start
.global _start
_start:
    li sp,0x80010000
    la t0,__bss_start
    la t1,__bss_end
1:  bgeu t0,t1,2f
    sw zero,0(t0)
    addi t0,t0,4
    j 1b
2:  li a0,0
    li a1,0
    call main
    li t0,0xf0000000
    sw zero,4(t0)
    li t1,1
    sw t1,0(t0)
3:  j 3b
