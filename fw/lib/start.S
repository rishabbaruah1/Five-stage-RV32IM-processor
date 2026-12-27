# Program startup. Runs after the boot ROM jumps to the start of the image.

    .section .text.start, "ax"
    .globl _start
_start:
    # A restart may arrive with interrupts still enabled.
    csrci mstatus, 8            # MIE
    csrw  mie, zero
    la    sp, __stack_top
    la    t0, __trap_stack_top
    csrw  mscratch, t0
    la    t0, trap_entry
    csrw  mtvec, t0

    # .data runs from a copy, so a reset without reloading the image starts with
    # the original values again.
    la    t0, __data_load
    la    t1, __data_start
    la    t2, __data_end
    bgeu  t1, t2, 2f
1:  lw    t3, 0(t0)
    sw    t3, 0(t1)
    addi  t0, t0, 4
    addi  t1, t1, 4
    bltu  t1, t2, 1b

2:  la    t1, __bss_start
    la    t2, __bss_end
    bgeu  t1, t2, 4f
3:  sw    zero, 0(t1)
    addi  t1, t1, 4
    bltu  t1, t2, 3b

4:  call  main
    csrci mstatus, 8
5:  wfi
    j     5b
