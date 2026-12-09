# RISC-V RV32IM Graduation Project

**Project:** Design and Simulation of a 32-bit RISC-V RV32IM Microcontroller with Hardware Interrupts and I²C Sensor Communication.

This repository contains the 32-bit graduation-project RTL, verification environment, I²C sensor-model integration, UART MMIO peripheral and engineering audit documentation. It is independent of the separate 16-bit CPU project with 14 instructions.

## Current verified snapshot — 9 December 2026

- Audit branch: `audit/engineering-audit-2026-12-08`
- Latest completed exact-head verification: [CI #755 — 7/7 jobs PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48327766772) on `dd09591483ae17dac3543e1e73907ccf75d6f7dc`.
- The tested commit adds the GNU RISC-V GCC bare-metal C build and an Icarus execution test; legacy firmware defaults remain unchanged.
- PR #17 remains [Draft / Open / Not merged](https://github.com/alguniedabdalluh-debug/-RISCV/pull/17); its base is `feature/mmio-i2c-controller`, not `main`.
- CI #755 verified 13 required library files, 54 instruction entries and 112 validation rows, byte-identical source/Arabic CSV mirrors and valid internal README links.
- Icarus revalidated mandatory machine CSR reads and write-intent rules, FENCE, memory access faults, RV32M/ALU stress, I²C CPU/sensor-BFM/IRQ/MRET integration, CPU UART polling TX/RX, simultaneous external/I²C/UART-RX interrupt service, and the GCC-compiled C application.
- UART RX interrupt service and simultaneous persistent interrupt levels passed again in CI #755. The ISR covers UART RX only; TX_DONE/error ISR cases remain open.
- All seven CI #755 jobs passed: Icarus simulation, Verilator lint, Yosys structural check, DII tandem reference, FPGA demo system, formal CSA invariant and Sail RVFI-DII reference.

## Current status at a glance

Implemented and digitally verified within bounded regressions: RV32IM core RTL, 54-entry selected ISA matrix, Machine CSR/trap paths, RV32M arithmetic, I²C controller and CPU sensor-BFM flow, standalone UART MMIO, CPU-driven UART polling TX/RX, UART RX Machine-mode ISR, and simultaneous external/I²C/UART RX level service through the existing combined MEIP input.

Still open: ISA-capability discovery for the deliberate `misa=0` implementation; UART TX_DONE/error ISR coverage; capture/queuing of short external interrupt pulses; PC-host interface definition and client/protocol; final waveform/evidence catalog. The GNU RISC-V GCC C application is now built and executed in RTL simulation. FPGA board and physical sensor are optional in the registration form.

## Engineering navigation

- [Approved-form requirements and acceptance status](docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md)
- [Implementation status](docs/IMPLEMENTATION_STATUS.md)
- [G1 bare-metal C/GCC bring-up status](docs/C_BAREMETAL_GCC_STATUS.md)
- [G2 C-driven I2C sensor access status](docs/C_BAREMETAL_I2C_STATUS.md)
- [Full engineering handoff](docs/PROJECT_HANDOFF_2026-12-08.md)
- [Architecture and interface](docs/ARCHITECTURE_AND_INTERFACE.md)
- [ISA baseline and FENCE decision](docs/ISA_BASELINE.md)
- [UART MMIO interface and verification](docs/UART_MMIO_INTERFACE.md)
- [CPU-to-UART and interrupt integration](docs/CPU_UART_INTEGRATION.md)
- [ISA matrix](docs/INSTRUCTION_MATRIX_54.csv)
- [Validation matrix](docs/VALIDATION_TEST_MATRIX.csv)
- [RISC project documentation library](مشروع%20RISC/README.md)

## Important evidence boundaries

CI #755 validated exact audit-branch head `dd09591483ae17dac3543e1e73907ccf75d6f7dc`. The audit branch remains a draft PR branch, not `main`. They are not a RISC-V ACT certification, complete formal proof of the core, physical sensor test, Intel Quartus Fitter/TimeQuest result, or FPGA bitstream/board operation. The FPGA-demo job is a digital simulation/structural target. Actual Questa `vlog/vsim` execution has not been established. The combined interrupt is a level OR, not a per-source priority controller or event FIFO. Do not report the audit branch as merged into `main`.

The RTL deliberately returns zero from `misa`. Its CSR access behavior is tested, but the separate non-standard platform mechanism required for software capability discovery has not yet been specified. Do not replace `misa=0` with a nonzero value without an explicit architectural decision.


## G1 — bare-metal C bring-up (verified in CI #753)

A freestanding C image, RV32 startup, linker script, separate IMEM/DMEM image generation and a CPU+UART integration test have been added under `firmware/c_baremetal/`. CI #753 built the ELF32/RISC-V executable using `riscv64-unknown-elf-gcc`, audited its entry point and RV32M disassembly, generated 128-word IMEM and 64-word DMEM images, then executed the compiled program on the production single-cycle core in Icarus. The testbench verified 13 UART bytes, DMEM store/load, MUL/DIVU/REMU, the RAM PASS marker, UART completion/error status and no trap. Exact log: `PASS C BARE-METAL GCC: 13 UART bytes, DMEM data load/store, RV32M MUL/DIVU/REMU, PASS marker, retired=2334`. See [run #753](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48322280842) and artifact `rv32im-gcc-baremetal-evidence` (ID 16295435068). This is digital simulation evidence, not physical UART/PC or FPGA operation.


## G2 — C-driven I2C sensor transaction (verified in CI #755)

A second freestanding C application has been added alongside the G1 baseline. It drives START, address-W, register pointer write, repeated START, address-R, final-byte NACK and STOP through CPU MMIO accesses; then enables the I2C DONE interrupt, clears it in a direct-mode Machine ISR through W1C, returns with MRET, and reports the sensor value through UART. The testbench reuses the stateful sensor-register BFM and checks the bus sequence, byte 0x5A, exactly one MEIP trap, interrupt deassertion, the arithmetic/RAM markers and the UART banner. CI #755 passed on exact head `dd09591483ae17dac3543e1e73907ccf75d6f7dc`. GNU `riscv64-unknown-elf-gcc` built the ELF32/RISC-V image, and Icarus printed `PASS C BARE-METAL I2C GCC: sensor=0x5A, START/WRITE/RESTART/READ/NACK/STOP, DONE IRQ/W1C/MRET, 15 UART bytes, no trap loss; retired=24412`. The ELF, MAP, disassembly, IMEM/DMEM images, VCD and log are in artifact `rv32im-gcc-baremetal-i2c-evidence` (ID 16297966226, SHA-256 `75f73103e151cefcbba8aaba7d6eedd51faf77986206504f13f8ff76503ca429`). This is digital simulation with a behavioral sensor BFM, not a physical sensor/FPGA result.


## G3 — GNU GCC UART Machine-mode ISR regression (candidate; verification pending)

A freestanding C image and Icarus integration test are being added to cover CPU-level RX_VALID/DATA read-to-clear, TX_DONE, FRAME_ERROR, RX_OVERRUN, CONFIG_ERROR, TX_OVERRUN and pending TX_DONE unmasking. The candidate expects seven Machine-mode ISR services with W1C and MRET. G3 remains OPEN until the exact-head GNU RISC-V GCC + Icarus run passes. See [UART Machine ISR verification status](docs/UART_MACHINE_ISR_STATUS.md).
