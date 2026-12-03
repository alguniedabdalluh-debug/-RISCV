# Implementation status — 2026-12-03

## Added
- Initial single-cycle SystemVerilog core in rtl/rv32im_zicsr_singlecycle_core.sv.
- Self-checking directed smoke testbench in tb/tb_top.sv.
- GitHub Actions workflow for Icarus Verilog simulation and Verilator lint.
- Architecture/interface and verification-plan documents.

## Not yet established
- The RTL has not yet been compiled or simulated in this authoring environment because Icarus Verilog and Verilator are unavailable here and package installation timed out.
- The GitHub Actions run is the next authoritative compile/lint/simulation gate. Until it finishes successfully, do not mark the RTL as passing.
- The current testbench is a smoke suite, not complete coverage of all 53 instructions or all corner cases.
- No FPGA synthesis, fitter, timing closure, or board test is possible before selecting a board/device and timing constraints.

## Required follow-up
- Resolve all simulator/linter findings from CI.
- Expand coverage to all 53 instructions and the exception/CSR matrix.
- Add independent randomized arithmetic differential testing.
- Review machine CSR/trap policy with the supervisor and final ISA contract.
- Add Quartus project files only after the FPGA device is selected.
