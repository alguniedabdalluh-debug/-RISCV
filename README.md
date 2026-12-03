# RISC-V Graduation Project

This repository is the working home for the graduation-project implementation.

## Current accepted design baseline
- Architecture: RISC-V, 32-bit.
- Target: RV32IM + Zicsr, single-cycle.
- Instruction matrix: 53 instructions in the latest approved baseline (not the older 60-instruction target).
- HDL intended by the latest reference: SystemVerilog.
- FPGA board: not selected yet.
- FPGA toolchain target: Intel Quartus.

## Repository map
- `docs/`: approved architecture decisions, study guide, audit, and test matrices.
- `rtl/`: intended location for synthesizable SystemVerilog source.
- `tb/`: intended location for self-checking testbenches.
- `.github/workflows/`: automated simulation workflow.

## Important source-status note
The current library contains a legacy student Quartus project with a multi-cycle FSM, as well as the newer single-cycle 53-instruction design reference documents. The legacy RTL is **not** silently copied into `rtl/`, because it is not the approved single-cycle target and would misrepresent project progress. The latest reference package currently supplies specifications, matrices, and audit documentation, but no verified complete RTL implementation for the approved target. Add the approved single-cycle RTL and testbench before expecting the simulation workflow to pass.

## Verification policy
A passing Python reference-model check is not an RTL simulation. RTL verification must be demonstrated by a simulator run (Icarus Verilog or another compatible SystemVerilog simulator) and retained logs/artifacts.
