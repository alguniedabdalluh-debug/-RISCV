# RISC-V RV32IM Graduation Project

**Project:** Design and Simulation of a 32-bit RISC-V RV32IM Microcontroller with Hardware Interrupts and I²C Sensor Communication.

This repository branch contains the 32-bit graduation-project RTL, verification environment, I²C sensor-model integration, UART MMIO peripheral and engineering audit documentation. It is independent of the separate 16-bit CPU project with 14 instructions.

## Current verified snapshot — 8 December 2026

- Audit branch: `audit/engineering-audit-2026-12-08`
- Latest full CI-verified SHA (RTL + documentation/library): `6b0b7681a8aaaa1875fadf616100797636ef4529`
- Last RTL-changing commit (UART RX recovery): `285795d3a08d552b491615224ece41e24faffa61`
- CI #716 full regression: **7/7 PASS** — [workflow run](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47989439066)
- CI #712 preceding UART/FENCE regression: **7/7 PASS** — [workflow run](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47983125982)
- CI #714 documentation/library reconciliation: **7/7 PASS** — [workflow run](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47988426973)
- PR #17: [Draft and not merged](https://github.com/alguniedabdalluh-debug/-RISCV/pull/17); base branch is `feature/mmio-i2c-controller`, not `main`.
- ISA matrix: 54 entries = 40 RV32I (including FENCE) + 8 RV32M + 6 Zicsr; MRET is additional and not counted. FENCE.I is outside scope.
- Latest Icarus log explicitly passes FENCE, standalone UART MMIO, and CPU/MMIO/I²C/Sensor BFM/IRQ/MRET integration.

## Current status at a glance

Implemented and digitally verified: core RTL, 54-row selected ISA matrix, Machine CSR/trap paths, RV32M arithmetic, I²C controller and CPU sensor-BFM flow, standalone UART MMIO and UART top-level hookup.

Still open: software-driven CPU↔UART MMIO/interrupt test; PC-host interface definition and client/protocol; a real bare-metal C application built by RISC-V GCC; final waveform/evidence catalog. FPGA board and physical sensor are optional in the registration form.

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

CI success is tied to the exact SHA above. It is not a RISC-V ACT certification, complete formal proof of the core, physical sensor test, Intel Quartus Fitter/TimeQuest result, or CPU-driven UART/PC protocol test. Do not report the audit branch as merged into `main`.
