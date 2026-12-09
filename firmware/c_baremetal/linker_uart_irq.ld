OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
  IMEM (rx) : ORIGIN = 0x80000000, LENGTH = 4096
  DMEM (rw) : ORIGIN = 0x90000000, LENGTH = 256
}

SECTIONS
{
  .text : ALIGN(4)
  {
    KEEP(*(.init))
    *(.text .text.*)
  } > IMEM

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

  .trap ORIGIN(IMEM) + 0x800 :
  {
    KEEP(*(.trap))
  } > IMEM

  _end = __bss_end;
  _stack_top = ORIGIN(DMEM) + LENGTH(DMEM);

  /DISCARD/ :
  {
    *(.comment)
    *(.note .note.*)
    *(.eh_frame .eh_frame.*)
  }

  ASSERT(SIZEOF(.text) <= 2048,
         "UART IRQ firmware text overlaps trap vector slot")
  ASSERT(SIZEOF(.trap) <= 256,
         "UART Machine ISR exceeds reserved slot")
  ASSERT(_end <= (_stack_top - 128),
         "DMEM data overlaps 128-byte stack reserve")
}
