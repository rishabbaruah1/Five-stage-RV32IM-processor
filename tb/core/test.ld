/* Programs for core_tb: everything in RAM, starting at the reset address. */
OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS
{
    . = 0x80000000;
    .text : { KEEP(*(.text.start)) *(.text*) }
    .data : ALIGN(16) { *(.data*) }
}
