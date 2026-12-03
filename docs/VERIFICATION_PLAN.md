# Verification plan and current evidence

## Completed automated checks
1. SystemVerilog-2012 compile and Icarus simulation.
2. Directed execution coverage for each of the 53 selected instruction mnemonics.
3. 640 RV32M differential results across 80 operand pairs, including divide-by-zero and signed overflow cases.
4. 800 RV32I register-ALU differential results across 80 operand pairs.
5. Load/store byte and halfword lane tests, including sign/zero extension and byte-strobe placement.
6. All six branch conditions, taken and not-taken examples, JAL/JALR link addresses and alignment behavior.
7. Six Zicsr operations, writable machine CSRs, read-only CSR write rejection, unsupported CSR illegal-instruction behavior.
8. ECALL, EBREAK, illegal instruction, misaligned load/store, misaligned control-transfer targets, MRET, and vectored machine external interrupt.
9. Verilator strict lint: `verilator --lint-only --timing -Wall`, with warnings treated as fatal by default.

## Booth multiplier unit verification\n- Dedicated RTL testbench: 256 directed operand pairs plus 100,000 seeded-random pairs.\n- Four independently selected operand signedness modes are checked per pair (401,024 comparisons).\n- Run on Icarus and Verilator; retain VCD/FST traces and GTKWave signal layout.\n- Run Yosys structural checks and generic synthesis statistics for both the Booth unit and integrated core.\n\n## Remaining verification work
1. Run the official RISC-V architectural tests where compatible with this deliberately selected 53-instruction profile; document exclusions such as FENCE.
2. Add seeded randomized reference-model testing for branches, loads/stores, CSR read-modify-write, and trap sequences.
3. Add stronger invariants/scoreboarding for x0, retirement, no-side-effects-on-trap, and CSR state transitions.
4. Evaluate synthesis-friendly structure and the critical path of the combinational multiplier/divider.
5. Inspect synthesis warnings, inferred latches, critical paths, and resource estimates.
6. After FPGA selection: Quartus Analysis & Synthesis, Fitter, TimeQuest, pin assignments, reset/clock constraints, and board bring-up.

A passing smoke or directed test is not full ISA compliance. Passing simulation does not establish timing closure or physical FPGA operation.
