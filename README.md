# RISC-V Graduation Project

This repository is the working home for the graduation-project implementation.

## Accepted design baseline
- Architecture: RISC-V, 32-bit.
- Core organization: single-cycle.
- Supported instruction matrix: exactly 53 instructions.
- Instruction groups: 39 selected RV32I + 8 RV32M + 6 Zicsr.
- Privileged return: MRET is implemented separately and is not counted among the 53.
- RTL language: SystemVerilog.
- FPGA toolchain target: Intel Quartus.
- FPGA development board: not selected yet.

## Repository map
- `docs/`: architecture decisions, study guide, source audit, instruction matrix, validation matrix, and status.
- `rtl/`: initial synthesizable SystemVerilog core.
- `tb/`: directed self-checking smoke testbench.
- `.github/workflows/`: Icarus Verilog simulation and Verilator lint workflow.
- `waves/`: GTKWave view configuration.

## Current implementation status
The main branch contains an initial single-cycle core and a directed smoke testbench. GitHub Actions run 86 on 2026-12-03 completed successfully for both the Icarus Verilog compile/simulation job and the Verilator lint job. This is evidence that the current smoke test compiles and passes and that the lint job exits successfully; it is not proof of complete coverage of all 53 instructions, exhaustive corner cases, Quartus synthesis, timing closure, or physical FPGA operation.

The older student Quartus archive contains a multi-cycle FSM and is retained as historical/reference material. It is not the active single-cycle implementation.

## Verification policy
A passing Python reference-model check is not an RTL simulation. Every claimed RTL pass must be tied to a recorded simulator run, exact commit, testbench scope, and retained log. A smoke-test pass must never be described as full 53-instruction verification.
