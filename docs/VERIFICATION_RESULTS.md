# Verification results — hardening pass 1

## Current working baseline
- 32-bit RV32 single-cycle core, SystemVerilog.
- Selected 53-instruction profile: 39 selected RV32I instructions (FENCE excluded), 8 RV32M, and 6 Zicsr.
- MRET is an additional machine-control instruction and is not counted in the 53.
- Core source: `rtl/rv32im_zicsr_singlecycle_core.sv`.
- Board/device is not selected; no Quartus project, pinout, or timing constraints are committed.

## Hardening changes completed on `hardening/rv32im-zicsr-v1`
- Corrected CSR read-only classification to use address bits [11:10], fixing false rejection of writable machine CSRs.
- Constrained MPP to Machine mode for this machine-only implementation; corrected reset, trap-entry, and MRET state handling.
- Added a two-flop synchronizer for the active-high external interrupt input, with generic and Intel Quartus synchronizer attributes.
- Corrected explicit comparison result sizing and byte-lane extraction.
- Made Verilator lint warnings fatal in CI; current RTL lint is clean.
- Added directed coverage across the selected 53 instruction mnemonics, MRET, synchronous traps, and vectored machine external interrupt entry.

## Latest verified CI run
- GitHub Actions run: [47013649175](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47013649175)
- Icarus Verilog simulation: passed all five testbenches.
- RV32M differential checks: 640 results across 80 operand pairs (16 directed + 64 seeded-random pairs).
- RV32I register-ALU differential checks: 800 results across 80 operand pairs (16 directed + 64 seeded-random pairs).
- Directed RV32I suite: passed, including load/store lanes, all six branch conditions, JAL/JALR, and U-type operations.
- Trap/CSR suite: passed, including ECALL, EBREAK, illegal instruction, misaligned accesses/targets, read-only CSR protection, MRET, and vectored interrupt.
- Verilator 5.032: `--lint-only --timing -Wall` passed with no RTL warnings.
- Yosys structural elaboration: `hierarchy -check; proc; opt; check -assert` found 0 structural problems and reported no inferred latches. Yosys reports one expected warning that the asynchronous-read register-file array is expanded into registers.
- Icarus emits sensitivity notices for `@*` blocks reading unpacked register-file and memory arrays. These are simulator sensitivity diagnostics; they are not compile failures and remain visible in logs.

## Not yet established — do not claim complete
- Official RISC-V architectural compliance-suite pass or formal verification.
- Exhaustive randomized testing of all load/store, branch, CSR, and exception combinations.
- Quartus synthesis, fitting, TimeQuest timing closure, resource utilization, or maximum frequency.
- Physical FPGA programming, board-level memory integration, reset/clock validation, and hardware bring-up.
- The combinational multiply/divide path may be timing-critical; its feasibility must be measured on the selected FPGA device.
- The combinational memory-read interface may not infer synchronous embedded block RAM directly; memory architecture must be evaluated against the selected FPGA.

## Release gate
Do not merge this hardening branch as a final implementation until the complete verification plan is reviewed, the selected device is synthesized and timed in Quartus, and board-level tests pass. The current pull request remains a draft.
\n\n## Booth multiplier feature branch (validation pending)\n- Dedicated radix-4 modified Booth RTL with 17 recoding groups and a balanced six-level carry-save reduction tree.\n- 68-bit internal rows, independent A/B signedness, 64-bit product output.\n- 401,024 directed/random comparison checks configured in the new unit testbench.\n- Icarus, Verilator, GTKWave VCD/FST conversion, and Yosys synthesis jobs are configured.\n- Do not count these checks as passing until the new feature-branch CI run completes successfully.\n