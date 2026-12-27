/* Memory layout of every program that runs from RAM (docs/architecture.md). */
OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    STACK (rw)  : ORIGIN = 0x80000000, LENGTH = 8K
    IMAGE (rwx) : ORIGIN = 0x80002000, LENGTH = 56K
}

__stack_top = ORIGIN(STACK) + LENGTH(STACK);
__trap_stack_size = 512;

SECTIONS
{
    .text : {
        KEEP(*(.text.start))
        *(.text .text.*)
        . = ALIGN(4);
    } > IMAGE

    .rodata : {
        *(.rodata .rodata.* .srodata .srodata.*)
        . = ALIGN(4);
    } > IMAGE

    /* The image holds the initial values of .data at __data_load. The program
     * uses a copy directly behind them, which start.S fills at every start. */
    __data_load = .;
    .data (__data_load + SIZEOF(.data)) : AT(__data_load) {
        __data_start = .;
        *(.data .data.* .sdata .sdata.*)
        . = ALIGN(4);
        __data_end = .;
    } > IMAGE

    .bss (NOLOAD) : ALIGN(4) {
        __bss_start = .;
        *(.bss .bss.* .sbss .sbss.* COMMON)
        . = ALIGN(4);
        __bss_end = .;
    } > IMAGE

    .trap_stack (NOLOAD) : ALIGN(16) {
        . = . + __trap_stack_size;
        __trap_stack_top = .;
    } > IMAGE

    __image_end = .;

    /DISCARD/ : { *(.comment) *(.note.*) *(.eh_frame*) }
}
