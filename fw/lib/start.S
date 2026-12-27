# Program startup. Runs after the boot ROM jumps to the start of the image.

    .equ MSTATUS_MIE, 1 << 3
    .equ BOOT_ROM,    0x00001000
    .equ GPIO_IN,     0x10001000
    .equ INTC_ENABLE, 0x10002004
    .equ SWITCH_7,    15        # bit number in GPIO_IN

    .section .text.start, "ax"
    .globl _start
_start:
    # This may be a restart without a hardware reset, so turn all interrupts off.
    csrci mstatus, MSTATUS_MIE
    csrw  mie, zero
    li    t0, INTC_ENABLE
    sw    zero, 0(t0)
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

# End of the program, also called directly by the firmware tests. If switch 7
# selects the boot loader, the next program can be loaded without a reset.
    .globl program_end
program_end:
    csrci mstatus, MSTATUS_MIE
    li    t0, GPIO_IN
    lw    t0, 0(t0)
    srli  t0, t0, SWITCH_7
    andi  t0, t0, 1
    beqz  t0, 5f
    li    t0, BOOT_ROM
    jr    t0
5:  wfi
    j     5b
