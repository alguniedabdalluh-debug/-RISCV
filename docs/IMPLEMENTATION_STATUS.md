# Implementation status — 2026-12-03

## Current working baseline
- 32-bit RV32 single-cycle core, SystemVerilog.
- Selected 53-instruction profile: 39 selected RV32I instructions (FENCE excluded), 8 RV32M, and 6 Zicsr.
- MRET is an additional machine-control instruction and is not counted in the 53.
- Core: `rtl/rv32im_zicsr_singlecycle_core.sv`.
- RV32M multiplier: `rtl/rv32m_booth_multiplier.sv`, radix-4 modified Booth, 17 recoding groups, carry-save compression tree, final 64-bit adder.
- Board/device is not selected; no Quartus project, pinout, or timing constraints are committed.

## Earlier hardening baseline
- Corrected CSR read-only classification, machine-only MPP handling, reset/trap/MRET state, comparison sizing, and byte-lane extraction.
- Added two-flop external interrupt synchronizer with Intel Quartus CDC attribute.
- Previous validated baseline run: [47013649175](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47013649175), with five Icarus testbenches, 640 RV32M results, 800 RV32I ALU results, strict Verilator lint, and Yosys structural check.

## Booth implementation and first test run
- Branch: `feature/radix4-booth-multiplier`.
- Draft PR: [#2](https://github.com/alguniedabdalluh-debug/-RISCV/pull/2).
- First Booth CI run: [47014908546](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47014908546).
- Icarus: all five core testbenches and the Booth unit test completed successfully.
- Booth unit result: 402,304 exact 64-bit comparisons (24×24 directed pairs + 100,000 seeded-random pairs, across all four signedness combinations). The latest testbench additionally requires coverage of all eight Booth recoding codes.
- Verilator timed Booth simulation: passed the same differential test.
- Yosys hierarchy/process/structural check: passed with zero reported structural problems. It reports expected array-to-register lowering warnings for the explicitly indexed partial-product/compressor arrays and register file.
- First strict Verilator lint attempt failed on a missing module timescale; the timescale was added in commit `28b081a`.
- First GTKWave conversion attempt failed; the conversion commands were corrected to the documented `vcd2fst` and `fst2vcd -o` forms, and waveform dumping was limited to the directed sweep. Full random regression still runs after waveform dumping stops.
- Later corrected runs are [47015308564](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47015308564), [47015728747](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47015728747), and [47015831590](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47015831590). The current full workflow is [47015987202](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47015987202), which includes the latest Booth, core-waveform, strict-lint, GTKWave conversion, and Yosys generic synthesis-comparison jobs; it is queued/pending at the time of this status update.

## Open verification gates
- Official RISC-V architectural certification tests with a DUT configuration and executable test harness.
- RVFI integration and riscv-formal proofs.
- Broader randomized integration tests for memory, branches, CSR sequences, and trap ordering.
- Quartus Analysis & Synthesis, Fitter, TimeQuest timing, resource utilization, and Fmax after selecting a concrete FPGA.
- Physical board programming, clock/reset/interrupt validation, and hardware bring-up.
- Timing impact of the 17-row Booth recoding/compression/final-adder path and the existing combinational divider must be measured on the target FPGA.
- The combinational memory-read interface may not infer synchronous embedded block RAM directly; the memory architecture must be evaluated against the selected device.

## Release gate
Do not merge this feature branch as a final implementation until corrected CI is green, the official architectural/formal verification path is exercised, the selected device is synthesized and timed, and board-level tests pass. The PR remains a draft.
