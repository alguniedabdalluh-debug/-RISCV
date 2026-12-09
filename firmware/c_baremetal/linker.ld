OUTPUT_ARCH(riscv)
ENTRY(_start)

/*
 * Current rv32_mmio_i2c_demo_top is Harvard-style at the wrapper level:
 * IMEM and DMEM are separate arrays; this ELF maps them to distinct apertures.
 */
MEMORY
{
    IMEM (rx) : ORIGIN = 0x80000000, LENGTH = 512
    DMEM (rw) : ORIGIN = 0x90000000, LENGTH = 256
}

SECTIONS
{
    .text : ALIGN(4)
    {
        KEEP(*(.init))
        *(.text .text.*)
    } > IMEM

    /* Constants and initialized variables are loaded into the separate DMEM image. */
    .rodata : ALIGN(4)
    {
        *(.rodata .rodata.*)
        *(.srodata .srodata.*)
    } > DMEM

    .data : ALIGN(4)
    {
        __data_start = .;
        *(.data .data.*)
        *(.sdata .sdata.*)
        __data_end = .;
    } > DMEM

    .bss (NOLOAD) : ALIGN(4)
    {
        __bss_start = .;
        *(.bss .bss.*)
        *(.sbss .sbss.*)
        *(COMMON)
        . = ALIGN(4);
        __bss_end = .;
    } > DMEM

    _end = .;
    _stack_top = ORIGIN(DMEM) + LENGTH(DMEM);

    /DISCARD/ : { *(.comment) *(.note .note.*) *(.eh_frame .eh_frame.*) }

    ASSERT(SIZEOF(.text) <= LENGTH(IMEM), "RV32 C image exceeds 128-word instruction memory")
    ASSERT(_end <= (_stack_top - 64), "DMEM static data overlaps the reserved 64-byte stack")
}
