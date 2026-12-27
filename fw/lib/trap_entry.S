# Trap entry. Interrupts stay disabled until MRET, so handlers never nest.
#
# mscratch holds the top of the trap stack while the program runs, and the
# program's stack pointer while a handler runs. Handlers therefore work even if
# the main stack has overflowed.

    .equ FRAME_SIZE, 64         # 16 caller-saved registers

    .text
    .globl trap_entry
    .balign 4
trap_entry:
    csrrw sp, mscratch, sp
    addi  sp, sp, -FRAME_SIZE
    sw    ra,  0(sp)
    sw    t0,  4(sp)
    sw    t1,  8(sp)
    sw    t2, 12(sp)
    sw    a0, 16(sp)
    sw    a1, 20(sp)
    sw    a2, 24(sp)
    sw    a3, 28(sp)
    sw    a4, 32(sp)
    sw    a5, 36(sp)
    sw    a6, 40(sp)
    sw    a7, 44(sp)
    sw    t3, 48(sp)
    sw    t4, 52(sp)
    sw    t5, 56(sp)
    sw    t6, 60(sp)
    csrr  a0, mcause
    call  trap_dispatch
    lw    ra,  0(sp)
    lw    t0,  4(sp)
    lw    t1,  8(sp)
    lw    t2, 12(sp)
    lw    a0, 16(sp)
    lw    a1, 20(sp)
    lw    a2, 24(sp)
    lw    a3, 28(sp)
    lw    a4, 32(sp)
    lw    a5, 36(sp)
    lw    a6, 40(sp)
    lw    a7, 44(sp)
    lw    t3, 48(sp)
    lw    t4, 52(sp)
    lw    t5, 56(sp)
    lw    t6, 60(sp)
    addi  sp, sp, FRAME_SIZE
    csrrw sp, mscratch, sp
    mret
