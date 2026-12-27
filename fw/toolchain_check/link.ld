/* RAM layout from docs/architecture.md. The stack sits below the image so that
 * an overflow runs into unmapped space instead of overwriting data. */
OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    STACK (rw)  : ORIGIN = 0x80000000, LENGTH = 8K
    IMAGE (rwx) : ORIGIN = 0x80002000, LENGTH = 56K
}

__stack_top = ORIGIN(STACK) + LENGTH(STACK);

SECTIONS
{
    .text   : { KEEP(*(.text.start)) *(.text .text.*) } > IMAGE
    .rodata : { *(.rodata .rodata.* .srodata .srodata.*) } > IMAGE
    .data   : { *(.data .data.* .sdata .sdata.*) } > IMAGE
    .bss    : { *(.bss .bss.* .sbss .sbss.* COMMON) } > IMAGE
}
