# Source and verification status

Updated: 2026-12-03

## Current repository contents
The repository currently contains the accepted single-cycle RV32IM + Zicsr 53-instruction baseline documents, instruction matrix, validation matrix, and an initial GitHub Actions simulation workflow.

## RTL status
The available older Quartus student archive is a multi-cycle design and is not the approved target. It is intentionally not placed in the active `rtl/` tree. The newer approved reference package currently contains documentation and matrices, not a complete verified RTL implementation.

## CI status
The workflow installs Icarus Verilog and compiles/runs a top-level testbench named `tb_top`. Until approved RTL files and `tb_top` are added, the workflow is expected to stop at the source-presence check. This is deliberate: a green CI badge without actually simulating the processor would be misleading.

## Next required engineering inputs
1. Approved synthesizable single-cycle SystemVerilog RTL.
2. Self-checking `tb_top` testbench and program/data memory initialization.
3. Simulator pass/fail criteria tied to the 53-instruction validation matrix.
4. After RTL verification: Quartus project targeting the selected FPGA board.
