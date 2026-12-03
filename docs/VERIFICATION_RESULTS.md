# Verification results — 2026-12-03

## Design baseline
- 32-bit RV32 single-cycle SystemVerilog core.
- Selected profile: 53 instructions = 39 selected RV32I (FENCE excluded), 8 RV32M, and 6 Zicsr.
- MRET is an additional machine-control instruction and is not counted in the 53.
- Board/device remains unselected; no Quartus device fit, TimeQuest timing closure, or physical FPGA test is claimed.

## Historical hardening baseline
- GitHub Actions run [47013649175](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47013649175) passed the pre-Booth hardening baseline.
- That run covered directed RV32I, CSR, trap, MRET, interrupt, 640 RV32M differential results, 800 RV32I register-ALU differential results, strict Verilator lint, and Yosys structural checking.
- This historical run does not validate the later Booth feature branch.

## Booth feature branch — verified CI
- Branch: `feature/booth-radix4-multiplier`.
- Commit: `ce8d471a11e3c3d522d6e0ba92a81e361ed77b11`.
- GitHub Actions run [47021826507](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47021826507): all three jobs completed successfully, including the dedicated Zicsr and illegal-decode regressions.
- Icarus Verilog:
  - Core directed smoke test passed; retired=43.
  - RV32M core-level differential test passed: 1,600 results across 200 operand pairs.
  - RV32I register-ALU differential test passed: 800 results across 80 operand pairs.
  - Trap/CSR test passed for synchronous traps, misalignment, read-only CSR protection across CSRRW/CSRRS/CSRRC/CSRRWI/CSRRSI/CSRRCI, MRET, vectored interrupt, unsupported CSR, illegal shift encodings, illegal load/store funct3, and excluded FENCE.
  - New `tb_zicsr_ops.sv` passed all six Zicsr operations, zero-source write suppression, `rd=x0` write semantics, and read-only `mcycle` access.
  - Extended RV32I ALU, load/store lanes, branches, JAL/JALR, and U-type tests passed.
  - Dedicated Booth RTL stress test passed: 401,024 signedness checks over 100,256 operand pairs.
- Independent Python Booth reference passed 401,024 comparisons over the same deterministic operand-pair sequence.
- Verilator 5.032:
  - Strict core RTL lint (`--lint-only --timing -Wall`) passed without RTL warnings.
  - Booth testbench compiled and ran; 401,024 signedness checks passed.
- GTKWave tooling:
  - GTKWave, `vcd2fst`, and `fst2vcd` were present.
  - VCD was generated, converted to FST, converted back to VCD, and the returned VCD passed signal-name checks for `product` and `booth_code`.
  - Simulation and synthesis artifacts were uploaded by CI. This verifies waveform generation/conversion, not a manual visual inspection of the GTKWave GUI.
- Yosys:
  - Hierarchy, process lowering, optimization, structural check, and generic synthesis completed.
  - `check -assert` reported 0 structural problems; no latches were inferred.
  - Generic synthesis is a technology-independent estimate, not FPGA resource/timing closure.
  - Yosys reports that the Booth intermediate arrays and register-file array are mapped to lists of registers. These are expected consequences of the current combinational arrays/register-file coding and must be considered in later device-specific resource analysis.
  - Generic mapped statistics in this run: 9,842 cells for the standalone Booth module and 40,939 cells in the synthesized core hierarchy. These are Yosys generic logic cells, not Intel FPGA ALMs/LABs.

## Verification limits — still open
- No formal proof or official RISC-V Architectural Certification Tests (ACT) run.
- The directed/random tests are substantial but not exhaustive over every instruction encoding, state combination, CSR interaction, or exception sequence.
- No independent ISA reference-model retirement trace comparison for the complete core has been completed.
- No Quartus Analysis & Synthesis, Fitter, TimeQuest timing report, device utilization, or maximum frequency is available because the FPGA part and board are not selected.
- No physical FPGA programming, board-level memory integration, reset/clock validation, or hardware bring-up has been performed.
- The combinational divider and multiplier may dominate the critical path; timing feasibility is unknown until the target device and constraints are defined.
- The asynchronous-read instruction/data memory contract may not infer embedded block RAM directly; memory implementation must be reviewed for the selected FPGA.

## Release policy
Do not merge or label the processor as fully compliant, error-free, or hardware-ready on the basis of these tests. Keep PR #3 as a draft until the remaining architectural, formal, platform, and hardware gates are reviewed.