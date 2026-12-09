# G3 — GNU GCC UART Machine-mode interrupt regression

Status: OPEN — G3 candidate added; exact-head GNU RISC-V GCC and Icarus acceptance pending.

## Coverage intent

The CPU-level integration regression targets seven distinct Machine-mode interrupt services:
1. Normal RX_VALID — DATA read-to-clear; input byte 0xC9.
2. TX_DONE for transmitted byte 0xA5.
3. Malformed RX stop bit — FRAME_ERROR sticky source.
4. RX_VALID and RX_OVERRUN simultaneously — MIE is held low while 0x31 is accepted and 0x32 is rejected; ISR reads the retained byte and W1C-clears overrun.
5. CONFIG_ERROR from invalid divider value 7.
6. TX_OVERRUN from writing 0xE7 while 0x6D is still transmitting.
7. A pending TX_DONE unmasked after the TX-overrun ISR.

TX_DONE is masked during the second transmission so TX_OVERRUN and final TX_DONE can be observed as separate interrupt services.

## Candidate implementation

- `firmware/c_baremetal/main_uart_irq.c`: freestanding C workload, ISR counters, stage markers, RV32M arithmetic and RAM PASS marker.
- `firmware/c_baremetal/trap_uart_irq.S`: direct-mode trap wrapper at `0x80000800`; saves caller-saved registers, calls the C service routine and returns with MRET.
- `firmware/c_baremetal/linker_uart_irq.ld`: separate 4-KB IMEM and 256-byte DMEM windows.
- `firmware/c_baremetal/Makefile.uartirq`: GNU RISC-V GCC build, ELF/MAP/disassembly and memory images.
- `tb/tb_c_baremetal_uart_irq_gcc.sv`: timed host RX stimulus, malformed framing and overrun generation, UART TX decoder, ISR counters and W1C/read-clear assertions.

## Acceptance gate

Do not mark G3 PASS until exact-head CI runs `riscv64-unknown-elf-gcc`, Icarus prints `PASS C BARE-METAL UART ISR GCC`, the TX bytes `0xA5`, `0x6D` and `UART IRQ PASS\r\n` are decoded, seven Machine interrupts are counted, RX_VALID+RX_OVERRUN are observed together, all sticky causes are cleared, MRET restores MIE, the PASS marker is present, and ELF/MAP/disassembly/IMEM/DMEM/VCD/log evidence is uploaded.

## Scope boundary

This is RTL simulation with timed host-side UART RX signals. It is not a physical UART/PC test, does not define the PC-host protocol and does not prove board electrical timing or FPGA operation.
