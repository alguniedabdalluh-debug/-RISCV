# RISC-V RV32IM Graduation Project

**Project:** Design and Simulation of a 32-bit RISC-V RV32IM Microcontroller with Hardware Interrupts and I²C Sensor Communication.

This repository contains the 32-bit graduation-project RTL, verification environment, I²C sensor-model integration, UART MMIO peripheral and engineering audit documentation. It is independent of the separate 16-bit CPU project with 14 instructions.

## Current verified snapshot — 8 December 2026

- Audit branch: `audit/engineering-audit-2026-12-08`
- Latest completed verification snapshot: `db08937aac2aa71e05133dd114a162e7bba3ad66` (CI #749, 7/7). The later branch refreshes in this documentation update do not change RTL.
- Latest completed exact-head verification: [CI #749 — 7/7 jobs PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48014136690).
- PR #17 remains [Draft / Open / Not merged](https://github.com/alguniedabdalluh-debug/-RISCV/pull/17); its base is `feature/mmio-i2c-controller`, not `main`.
- The CI library guard passed: 13 required library files, 54 instruction entries (40 RV32I including FENCE + 8 RV32M + 6 Zicsr), 110 validation rows, synchronized CSV copies and valid internal README links.
- Icarus revalidated mandatory machine CSR reads and write-intent rules, FENCE, memory access faults, RV32M/ALU stress, I²C CPU/sensor-BFM/IRQ/MRET integration, CPU UART polling TX/RX, and simultaneous external/I²C/UART-RX interrupt service.
- UART RX interrupt service and simultaneous persistent interrupt levels passed in CI #747 and were rerun on later exact documentation heads. The ISR covers UART RX only; TX_DONE/error ISR cases remain open.
- All seven CI #749 jobs passed: Icarus simulation, Verilator lint, Yosys structural check, DII tandem reference, FPGA demo system, formal CSA invariant and Sail RVFI-DII reference.

## Current status at a glance

Implemented and digitally verified within bounded regressions: RV32IM core RTL, 54-entry selected ISA matrix, Machine CSR/trap paths, RV32M arithmetic, I²C controller and CPU sensor-BFM flow, standalone UART MMIO, CPU-driven UART polling TX/RX, UART RX Machine-mode ISR, and simultaneous external/I²C/UART RX level service through the existing combined MEIP input.

Still open: ISA-capability discovery for the deliberate `misa=0` implementation; UART TX_DONE/error ISR coverage; capture/queuing of short external interrupt pulses; PC-host interface definition and client/protocol; a real bare-metal C application built by RISC-V GCC; final waveform/evidence catalog. FPGA board and physical sensor are optional in the registration form.

## Engineering navigation

- [Approved-form requirements and acceptance status](docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md)
- [Implementation status](docs/IMPLEMENTATION_STATUS.md)
- [G1 bare-metal C/GCC bring-up status](docs/C_BAREMETAL_GCC_STATUS.md)
- [Full engineering handoff](docs/PROJECT_HANDOFF_2026-12-08.md)
- [Architecture and interface](docs/ARCHITECTURE_AND_INTERFACE.md)
- [ISA baseline and FENCE decision](docs/ISA_BASELINE.md)
- [UART MMIO interface and verification](docs/UART_MMIO_INTERFACE.md)
- [CPU-to-UART and interrupt integration](docs/CPU_UART_INTEGRATION.md)
- [ISA matrix](docs/INSTRUCTION_MATRIX_54.csv)
- [Validation matrix](docs/VALIDATION_TEST_MATRIX.csv)
- [RISC project documentation library](مشروع%20RISC/README.md)

## Important evidence boundaries

CI #749 validated the documented snapshot `db08937aac2aa71e05133dd114a162e7bba3ad66`; later audit-branch commits in this refresh are documentation/matrix-only. These results belong to the draft audit branch, not to `main`. They are not a RISC-V ACT certification, complete formal proof of the core, physical sensor test, Intel Quartus Fitter/TimeQuest result, or FPGA bitstream/board operation. The FPGA-demo job is a digital simulation/structural target. Actual Questa `vlog/vsim` execution has not been established. The combined interrupt is a level OR, not a per-source priority controller or event FIFO. Do not report the audit branch as merged into `main`.

The RTL deliberately returns zero from `misa`. Its CSR access behavior is tested, but the separate non-standard platform mechanism required for software capability discovery has not yet been specified. Do not replace `misa=0` with a nonzero value without an explicit architectural decision.


## G1 — bare-metal C bring-up candidate (verification pending)

A freestanding C image, RV32 startup, linker script, separate IMEM/DMEM image generation and a CPU+UART integration test have been added under `firmware/c_baremetal/`. The local LLVM/Clang cross-target sanity build produced an ELF32 RISC-V image and passed the static image/ISA checks. **This does not yet satisfy the required GNU RISC-V GCC build or RTL simulation.** The acceptance gate is the exact-head GitHub Actions run using `gcc-riscv64-unknown-elf`; G1 remains open until the compiled C image executes and the expected UART/RAM evidence passes.
