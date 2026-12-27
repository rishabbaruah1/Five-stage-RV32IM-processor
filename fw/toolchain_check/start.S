# Entry point for the compiler check only. The real startup code, which also
# copies .data and clears .bss, is Phase 6 work.

    .section .text.start
    .globl _start
_start:
    la    sp, __stack_top
    csrr  a0, mhartid           # needs Zicsr
    fence.i                     # needs Zifencei
    call  main
1:  wfi
    j     1b
