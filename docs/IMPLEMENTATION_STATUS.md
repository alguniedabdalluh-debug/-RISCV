# Implementation status — 2026-12-07

## Accepted baseline
- RV32, 32-bit, single-cycle architecture.
- Exactly 53 supported instructions: 39 selected RV32I + 8 RV32M + 6 Zicsr.
- MRET is implemented separately and is excluded from the 53-instruction matrix.
- SystemVerilog is the RTL language.
- Board selection, physical pinout, and final timing constraints remain open.

## Current main-branch artifacts
- `rtl/rv32im_zicsr_singlecycle_core.sv`: initial single-cycle RTL module.
- `tb/tb_top.sv`: directed self-checking smoke testbench.
- `.github/workflows/rtl-simulation.yml`: Icarus Verilog compile/run and Verilator lint jobs.
- `docs/INSTRUCTION_MATRIX_53.csv` and `docs/VALIDATION_TEST_MATRIX.csv`: design and verification matrices.
- `waves/rv32m_core.gtkw`: GTKWave layout.

## Verified CI evidence
GitHub Actions run 86 on main commit `9cfff39a7d4c477d744e55bb576aaa1d6ed61d39`, started 2026-12-03 01:56:52 UTC and completed successfully:
- Icarus job: dependency installation, SystemVerilog compile, and self-checking testbench execution all completed successfully.
- Verilator job: installation and lint command completed successfully.
- The Verilator command uses `-Wno-fatal`; job success alone does not establish that there are no lint warnings.
- This run covers the committed smoke test only. It is not a full architectural regression for all 53 instructions.

## Remaining verification gaps
- Extend instruction-level tests to every row in the 53-instruction matrix.
- Add missing coverage for SRA, SLTI, SLTIU, SLLI, SRLI, LB, LH, BNE, BLT, BGE, BLTU, BGEU, JAL, JALR, ECALL, EBREAK, CSRRC, CSRRWI, CSRRSI, and CSRRCI.
- Add independent directed and randomized tests for signed/unsigned arithmetic, division by zero, signed overflow, CSR write suppression, read-only/unsupported CSR access, traps, MRET, and interrupts.
- Establish reference-model differential testing with reproducible seeds and retirement traces.
- Review all RTL semantic risks and latch/width/signedness warnings; retain logs and waves.
- Run Quartus Analysis & Synthesis, Fitter, and Timing Analyzer only after selecting a supported FPGA device and defining constraints.
- Perform physical board programming and system tests only after board selection.

## Interpretation
The project has advanced beyond the earlier file-only readiness stage: the initial RTL is present and one CI smoke run is green. The core remains an initial implementation, not a fully verified 53-instruction processor and not yet a board-tested design.
