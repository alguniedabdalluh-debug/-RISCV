# G2 — C bare-metal I2C sensor access

Status: PASS — GNU RISC-V GCC build and CPU/MMIO/I2C/sensor/interrupt/UART simulation verified in GitHub Actions CI #755.

## Exact verification record

- Workflow: [CI #755](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48327766772), all 7 jobs PASS.
- Tested commit: `dd09591483ae17dac3543e1e73907ccf75d6f7dc`.
- Icarus job: `148387464476`, 68/68 steps PASS; G2 build/test/artifact steps 61–64 all PASS.
- Compiler: GNU `riscv64-unknown-elf-gcc`, target `-march=rv32im_zicsr -mabi=ilp32`.
- Image: ELF32, little-endian RISC-V, entry `0x80000000`; IMEM 512 words and DMEM 64 words; direct trap handler `trap_entry` at `0x800007C0`; disassembly includes MUL/DIVU/REMU/MRET.
- Sensor transaction: the stateful behavioral BFM verified START, write address `0xA0`, register pointer `0x02`, repeated START, read address `0xA1`, one byte read, final NACK and STOP. The CPU reads `0x5A` from sensor register `0x02`.
- Interrupt: one Machine external interrupt (`mcause=0x8000000B)); ISR preserves caller temporary registers, clears I2C DONE through W1C at IRQ_STATUS bit 1, waits for the synchronized interrupt level to deassert and returns with MRET. The test confirms MIE restored, no lost/retriggered level, and released SCL/SDA after STOP.
- CPU / memory checks: scratch DMEM stores/loads, expected RV32M MUL/DIVU/REMU values, cleared I2C STATUS/IRQ_STATUS, PASS marker `0xC0DEC0DE`, and no unexpected trap.
- UART: all 15 bytes of `RV32 I2C PASS\\r\\n` decoded correctly; TX ready/TX_DONE and no UART error flags.
- Exact result: `PASS C BARE-METAL I2C GCC: sensor=0x5A, START/WRITE/RESTART/READ/NACK/STOP, DONE IRQ/W1C/MRET, 15 UART bytes, no trap loss; retired=24412`.

## Evidence artifact

Artifact `rv32im-gcc-baremetal-i2c-evidence`, ID `16297966226`, SHA-256 `75f73103e151cefcbba8aaba7d6eedd51faf77986206504f13f8ff76503ca429`.

Contains the ELF, linker MAP, disassembly, ELF section/header report, 512-word IMEM HEX, 64-word DMEM HEX, Icarus log and VCD waveform (about 20.9 MB uncompressed).

## Scope boundary

This is a bounded digital RTL simulation with an I2C sensor behavioral model (BFM). It is not a physical sensor transaction or FPGA/DE10-Lite demonstration. It does not prove analog rise/fall times, pull-up sizing, electrical compatibility, Quartus fitting, timing closure, board pin assignment, physical UART/PC or a defined PC-host application protocol.


## Latest revalidation — CI #760

G2 was rebuilt and executed again on exact tested head `1cd884c50cadc5cd65300092da6a8c3e23f579da` in [CI #760](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48340964873). Exact result remained `PASS C BARE-METAL I2C GCC: sensor=0x5A, START/WRITE/RESTART/READ/NACK/STOP, DONE IRQ/W1C/MRET, 15 UART bytes, no trap loss; retired=24412`. Latest G2 bundle is artifact `rv32im-gcc-baremetal-i2c-evidence`, ID `16301524657`. The sensor is a behavioral BFM; no physical sensor/FPGA claim is made.
