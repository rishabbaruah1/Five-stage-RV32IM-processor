/* The boot ROM has no writable data. Its stack is the top of the RAM area that
 * later becomes the program's stack. */
OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    ROM (rx) : ORIGIN = 0x00001000, LENGTH = 4K
}

__stack_top = 0x80002000;

SECTIONS
{
    .text   : { KEEP(*(.text.start)) *(.text .text.*) } > ROM
    .rodata : { *(.rodata .rodata.* .srodata .srodata.*) } > ROM
    .data   : { *(.data .data.* .sdata .sdata.*) } > ROM
    .bss    : { *(.bss .bss.* .sbss .sbss.* COMMON) } > ROM
    /DISCARD/ : { *(.comment) *(.note.*) *(.eh_frame*) }
}

ASSERT(SIZEOF(.data) + SIZEOF(.bss) == 0, "The boot ROM cannot hold variables")
