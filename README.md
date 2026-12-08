# RISC-V RV32IM Graduation Project

**Project:** Design and Simulation of a 32-bit RISC-V RV32IM Microcontroller with Hardware Interrupts and I²C Sensor Communication.

This repository branch contains the 32-bit graduation-project RTL, verification environment, I²C sensor-model integration, UART MMIO peripheral and engineering audit documentation. It is independent of the separate 16-bit CPU project with 14 instructions.

## Current verified snapshot — 8 December 2026

- Audit branch: `audit/engineering-audit-2026-12-08`
- PR head under test: `79faa291f2d4cb5774931efcc48ee1665e6a0a60` (GitHub PR merge-test commit: `da7fb978ad7861425690f9589f5cb18b4a420bef`).
- Latest CI #719: **7/7 jobs PASS** — [workflow run](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48000108577).
- Previous full regression #718: **7/7 PASS** — [workflow run](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47996657132).
- PR #17: [Draft and not merged](https://github.com/alguniedabdalluh-debug/-RISCV/pull/17); base branch is `feature/mmio-i2c-controller`, not `main`.
- ISA matrix: 54 entries = 40 RV32I (including FENCE) + 8 RV32M + 6 Zicsr; MRET is additional and not counted. FENCE.I is outside scope.
- Latest Icarus log explicitly passes FENCE, standalone UART MMIO, CPU/MMIO/I²C/sensor-BFM/IRQ/MRET integration, and CPU-driven UART TX/RX polling (`0xA5` TX, `0x3C` RX). Sail reference comparison passes 45 smoke instructions plus 70 extended RV32I events.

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

CI #719 validates the PR merge-test commit shown above. It is not a RISC-V ACT certification, complete formal proof of the core, physical sensor test, Intel Quartus Fitter/TimeQuest result, UART ISR test, or PC-host protocol test. Do not report the audit branch as merged into `main`.
