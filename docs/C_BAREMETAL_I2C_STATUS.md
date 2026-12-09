# G2 — C bare-metal I2C sensor access

Status: OPEN — implementation candidate; exact-head GNU GCC/Icarus verification pending.

## Design

The application in \`firmware/c_baremetal/main_i2c.c\` drives the I2C controller through the production CPU data port. The behavioral sensor BFM is attached only to the resolved open-drain SCL/SDA pins; it does not write the DUT's MMIO registers.

Sequence:
1. Configure mtvec at \`0x800007C0\`, MEIE and global MIE.
2. Configure the I2C controller, divider 249 and 7-bit target \`0x50\`.
3. START; transmit address-W; write sensor pointer \`0x02\`.
4. Repeated START; transmit address-R; receive one byte; NACK the final byte; STOP.
5. Enable DONE interrupt. The ISR preserves \`t0/t1\`, W1C-clears IRQ_STATUS bit 1, allows interrupt synchronizer deassertion, and executes MRET.
6. Confirm sensor value \`0x5A\`, cleared I2C status and exactly one MEIP trap, then report \`RV32 I2C PASS\\r\\n\` over UART.

## Verification candidate

- \`firmware/c_baremetal/Makefile.i2c\`: ELF and memory-image build for 512-word IMEM and 64-word DMEM.
- \`firmware/c_baremetal/linker_i2c.ld\`: IMEM text and direct-mode trap slot, separate DMEM sections, stack collision guard based on \`__bss_end\`.
- \`firmware/c_baremetal/trap_i2c.S\`: register-preserving I2C DONE ISR.
- \`tb/tb_c_baremetal_i2c_gcc.sv\`: SCL/SDA sensor BFM integration, UART frame monitor, Machine interrupt and RAM assertions.
- \`scripts/check_rv32_baremetal_image.py --trap-entry 0x800007C0\`: ELF32, ISA, memory depth and trap-vector guard.

A local LLVM/Clang cross-target check passed; this is not GNU GCC/RTL acceptance. G2 remains OPEN until GitHub Actions builds the image using GNU RISC-V GCC and the Icarus testbench prints \`PASS C BARE-METAL I2C GCC\` on the exact tested commit.

## Scope boundary

This is digital behavioral-sensor simulation only. It does not prove a physical I2C sensor, board-level open-drain pads, pin assignments, Quartus fit/timing or DE10-Lite operation.
