# Reset entry in the boot ROM.

    .section .text.start, "ax"
    .globl _start
_start:
    la    sp, __stack_top
    la    t0, 1f
    csrw  mtvec, t0
    call  boot_main             # returns the program's entry address
    fence.i                     # discard instructions fetched before loading
    jr    a0

    # An exception here is a bug in the ROM. Stop instead of looping.
    .balign 4
1:  wfi
    j     1b
