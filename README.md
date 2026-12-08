# RISC-V RV32IM Graduation Project

**Project:** Design and Simulation of a 32-bit RISC-V RV32IM Microcontroller with Hardware Interrupts and I²C Sensor Communication.

This repository branch contains the 32-bit graduation-project RTL, verification environment, I²C sensor-model integration, UART MMIO peripheral and engineering audit documentation. It is independent of the separate 16-bit CPU project with 14 instructions.

## Current verified snapshot — 8 December 2026

- Audit branch: `audit/engineering-audit-2026-12-08`
- Latest completed exact-head verification: CI #735 passed 7/7 on tested commit `b885156d42ad8f397b3326707949beabf37e46b0`. The live PR #17 page shows the current branch head, which may include newer documentation-only commits.
- Latest exact-head GitHub Actions run: [#735 — 7/7 jobs PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48007225836).
- PR #17 remains [Draft / Open / Not merged](https://github.com/alguniedabdalluh-debug/-RISCV/pull/17); its base is `feature/mmio-i2c-controller`, not `main`.
- The run's library guard passed: 13 required library files, 54 instruction entries (40 RV32I including FENCE + 8 RV32M + 6 Zicsr), 109 validation rows, synchronized CSV copies and valid internal README links.
- Icarus passed the fetch-fault-over-MEI priority regression, FENCE, UART unit, I²C CPU/sensor-BFM/IRQ/MRET integration, and CPU-driven UART polling TX/RX (`0xA5` transmitted, `0x3C` received). The CPU UART polling test keeps `IRQ_EN=0`; it does not verify a UART ISR.
- The seven successful jobs were Icarus simulation, Verilator lint, Yosys structural check, DII tandem reference, FPGA demo system, formal CSA invariant, and Sail RVFI-DII reference.
## Current status at a glance

Implemented and digitally verified within bounded regressions: core RTL, 54-entry selected ISA matrix, Machine CSR/trap paths, RV32M arithmetic, I²C controller and CPU sensor-BFM flow, standalone UART MMIO, and CPU-driven UART polling TX/RX over the real top-level MMIO path.

Still open: UART Machine-mode ISR and simultaneous external/I²C/UART interrupt servicing; PC-host interface definition and client/protocol; a real bare-metal C application built by RISC-V GCC; final waveform/evidence catalog. FPGA board and physical sensor are optional in the registration form.

## Engineering navigation

- [Approved-form requirements and acceptance status](docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md)
- [Implementation status](docs/IMPLEMENTATION_STATUS.md)
- [Full engineering handoff](docs/PROJECT_HANDOFF_2026-12-08.md)
- [ISA baseline and FENCE decision](docs/ISA_BASELINE.md)
- [UART MMIO interface and verification](docs/UART_MMIO_INTERFACE.md)
- [ISA matrix](docs/INSTRUCTION_MATRIX_54.csv)
- [Validation matrix](docs/VALIDATION_TEST_MATRIX.csv)
- [RISC project documentation library](مشروع%20RISC/README.md)

## Important evidence boundaries

CI #735 validates commit `b885156d42ad8f397b3326707949beabf37e46b0`, not later documentation-only branch-tip commits. Check [PR #17](https://github.com/alguniedabdalluh-debug/-RISCV/pull/17) for the current head and [GitHub Actions](https://github.com/alguniedabdalluh-debug/-RISCV/actions) for the newest workflow result. These results belong to the draft audit branch, not to `main`. They are not a RISC-V ACT certification, complete formal proof of the core, physical sensor test, Intel Quartus Fitter/TimeQuest result, UART ISR test, or PC-host protocol test. Do not report the audit branch as merged into `main`.
