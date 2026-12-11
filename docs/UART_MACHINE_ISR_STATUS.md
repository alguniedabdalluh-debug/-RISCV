# G3 — GNU GCC UART Machine-mode interrupt regression

Status: **PASS — exact-head GNU RISC-V GCC build and Icarus execution in CI #760**.

## Exact verification record

- Workflow: [CI #760](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48340964873), all 7/7 jobs PASS.
- Tested commit: `1cd884c50cadc5cd65300092da6a8c3e23f579da`.
- Icarus job: `148434976063`; G3 build, compile, execution and evidence-upload steps 65–68 all PASS.
- Compiler: GNU `riscv64-unknown-elf-gcc`, target `-march=rv32im_zicsr -mabi=ilp32`.
- Image audit: ELF32/RISC-V entry `0x80000000`; IMEM 1024 words, DMEM 64 words; trap entry `0x80000800`; disassembly/image audit includes MUL/DIVU/REMU and MRET.
- Exact Icarus result: `PASS C BARE-METAL UART ISR GCC: RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN Machine ISR, RX read-clear, W1C, 7 traps, 17 UART TX bytes; retired=4340`.
- Waveform: `build/c_baremetal_uart_irq_gcc.vcd`; log: `build/c_baremetal_uart_irq_gcc.log`.
- Artifact: `rv32im-gcc-baremetal-uart-isr-evidence`, ID `16301534746`, SHA-256 `a59c8fad3c44ae356cfc9e13ce065555ef0bcc3139c7bd988d3022419b7a8ad6`.

## Verified coverage

The CPU executes a freestanding C program compiled by GNU RISC-V GCC. The integration test validates seven Machine-mode services covering:
1. RX_VALID — DATA read-to-clear, host byte `0xC9`.
2. TX_DONE for transmitted byte `0xA5`.
3. Malformed RX stop bit — FRAME_ERROR.
4. RX_VALID and RX_OVERRUN together while MIE is masked; retained RX byte is read and overrun is W1C-cleared.
5. CONFIG_ERROR from invalid divider configuration.
6. TX_OVERRUN after a write while TX is busy.
7. Pending TX_DONE delivered after its interrupt mask is restored.

The test also checks sticky cause clearing, MRET return, decoded TX output (17 bytes, including the UART PASS banner), final UART status/IRQ state, the firmware PASS marker and retired-instruction count. The build generates and audits the ELF, MAP, disassembly and IMEM/DMEM images before simulation.

## Scope boundary

This is a bounded RTL simulation using a timed host-side UART model. It proves neither a physical UART link nor a PC client/protocol. It does not establish FPGA board operation, electrical timing closure, or actual hardware validation. Short external interrupt pulse capture/event queueing remains a separate open item.


---

## Exact-head refresh — CI #765 (9 December 2026)

The G3 evidence above was rerun on exact project head `2dc31d04d16394dd350f657a1956e92c41efcc78` in [CI #765](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48347209799), with all seven workflow jobs successful. The GCC UART ISR evidence artifact for this run is `rv32im-gcc-baremetal-uart-isr-evidence`, ID **16307905025**, SHA-256 `81d96198c16ba2225bad75bbaf018f9f0a90781571b2d8afff40c788e1294869`.

CI #765's Icarus job rebuilt and reran the G3 firmware path successfully. Exact functional result remains: RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN Machine ISR, RX read-clear, W1C, seven traps, 17 UART TX bytes, 4,340 retired instructions. The older CI #760 artifact reference above is retained as historical evidence, not the latest artifact.

Scope remains bounded to RTL simulation and the timed UART host model. This does not prove a physical UART cable/link, PC-side application/protocol, FPGA board operation, or short external IRQ pulse capture.
