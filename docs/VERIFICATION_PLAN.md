# Verification plan and evidence status

## Verified simulation and structural checks
1. SystemVerilog-2012 compilation and Icarus self-checking simulation.
2. Core smoke program: 43 retired instructions.
3. RV32M integration: 1,600 differential results over 200 operand pairs.
4. RV32I register-ALU: 800 differential results over 80 operand pairs.
5. Directed load/store lanes, six branch conditions, JAL/JALR, and U-type operations.
6. Six Zicsr operations, zero-source write suppression, rd=x0 behavior, read-only CSR access semantics, mandatory machine identification and mconfigptr CSR visibility/MISA WARL behavior, field-level MIP writes, and writable machine counter/read-only user alias behavior.
7. Synchronous traps, illegal decode cases, misalignment, MRET, and vectored external interrupt.
8. Booth unit: 256 directed plus 100,000 seeded-random operand pairs × four signedness modes = 401,024 checks in Icarus and Verilator.
9. Independent Python Booth arithmetic reference: 401,024 comparisons.
10. Verilator strict lint; Yosys structural checks and generic synthesis; GTKWave VCD/FST conversion checks.

## Formal verification — scope is intentionally limited
An SMT-based flow using Yosys 0.52 and Z3 is active in CI. Run [47023467332](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47023467332) passed the property that the actual RTL carry-save reduction tree preserves the modulo-2^68 sum of its 17 generated partial products for arbitrary 32-bit operands and both signedness controls.

This is a formal proof of the compressor-tree sum invariant only. It does NOT prove the Booth recoding table, full 64-bit product equivalence, RV32M instruction semantics, or the complete processor.

## Architectural verification still required
1. Review the 53-instruction profile against the unmodified ISA specifications. This is a selected subset, not a claim of complete RV32I compliance; FENCE is excluded.
2. ACT4 audit: no complete published certification profile matches this selected subset; FENCE is excluded and the machine-mode implementation is restricted. Only individually reviewed exploratory unprivileged test files may be considered; no ACT certification is claimed. See [ARCHITECTURAL_TRACE_AND_ACT_AUDIT.md](ARCHITECTURAL_TRACE_AND_ACT_AUDIT.md).
3. A testbench retirement monitor records PC, instruction, next PC, rd/write data, memory effects, trap details, and CSR transitions; it checks x0, retirement accounting, PC continuity, and suppression of ordinary side effects on traps. The fixed 43-event smoke trace is checked by an independent Python oracle with four negative controls. A bounded Sail 0.13.1 RVFI-DII comparison has passed for the first 23 sequential arithmetic instructions (all RV32M operations), plus a taken BEQ, branch-target ADDI, LUI, and AUIPC. Seven intervening memory events are replaced with NOP fillers and are not checked. The extended 62-event Sail comparison has passed for ALU, all six branches, JAL/JALR, U-type PC-relative behavior, and directed byte-lane load/store accesses. Memory coverage is limited to three words in a 1 KiB testbench array; full 64 KiB map, CSR/trap, random-program, and full-core comparison remain open. See [ARCHITECTURAL_TRACE_AND_ACT_AUDIT.md](ARCHITECTURAL_TRACE_AND_ACT_AUDIT.md) and [SAIL_RVFI_DII_INTEGRATION.md](SAIL_RVFI_DII_INTEGRATION.md).
4. Expand seeded randomized tests for branches, load/store, CSR read-modify-write, and trap sequences.
5. Add assertions/scoreboards for x0, retirement accounting, no side effects on trap, and CSR state transitions.

## Platform and implementation gates
1. Review the combinational divider and Booth critical paths and synthesis warnings.
2. Review asynchronous-read instruction/data memory against the selected FPGA's RAM resources.
3. After board/device selection, run Quartus Analysis & Synthesis, Fitter, TimeQuest, pin assignments, clock/reset constraints, and resource/timing review.
4. Program the physical board and test reset, instruction/data memories, interrupts, and representative programs.

A passing smoke, directed, randomized, or partial formal test is not full ISA compliance. No timing closure or physical FPGA operation is claimed until measured on the selected device.
