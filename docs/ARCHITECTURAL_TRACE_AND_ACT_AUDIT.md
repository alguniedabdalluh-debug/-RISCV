# Architectural retirement trace and ACT applicability audit

## Retirement event monitor (first integration stage)

The testbench-only monitor `tb/rv32_retirement_trace_monitor.sv` is attached to `tb_top` through hierarchical RTL signals. It deliberately does not change the synthesizable core interface.

The CSV artifact `build/retirement_trace.csv` records one row for each observed instruction boundary, with:
- sequence / pre-edge `minstret`, current PC, instruction, and selected next PC;
- destination register, effective register-write indication, and write value;
- synchronous trap flag, cause, and trap value;
- effective and aligned memory addresses, read data, write data, and byte strobes;
- CSR write intent, CSR address, old/new values, and machine trap-state snapshots.

Sampling is at the rising edge before nonblocking architectural state updates. Therefore PC, operands, result, memory controls, CSR old/new values, and `minstret` all describe the instruction being accepted at that edge. A trap entry is logged as an instruction boundary but is not counted as a retired instruction, matching this core's `minstret` behavior.

The monitor currently checks:
1. x0 remains zero at every sampled edge;
2. the pre-edge retirement counter matches the number of preceding non-trapping instruction boundaries;
3. a synchronous trap suppresses ordinary register writes, CSR writes, and data-memory stores.

This is an observability/invariant layer, **not yet an independent ISA reference comparison**. It does not claim that the DUT's decoded instruction, result, branch target, load value, or CSR transition is architecturally correct. The next implementation stage must feed the trace to an independent model and compare each architectural event, then add deliberate fault injection to prove mismatches are detected.

## Reference-model selection

Sail RISC-V is the preferred independent semantic reference. The upstream project describes Sail as a formal ISA specification adopted by RISC-V International and provides a runnable `sail_riscv_sim` executable for ELF programs. Its model supports configurable ISA/platform behavior and trace facilities. Pin a specific Sail release/commit and configuration in the repository before relying on its output; do not silently follow a moving branch.

Useful upstream references:
- Sail RISC-V: https://github.com/riscv/sail-riscv
- Sail model overview and executable simulator instructions: https://github.com/riscv/sail-riscv#using-the-sail-risc-v-specification

A practical integration will need a reproducible ELF program image, a matching RV32 configuration, deterministic memory initialization, and a defined event format. The present core has a Harvard combinational-memory testbench contract rather than a standard bus or RVFI interface. The testbench monitor is therefore a first step, not a drop-in RVFI implementation. A future adapter can normalize its CSV events to a reference trace format or compare state snapshots at each retirement boundary.

## ACT4 applicability assessment (3 December 2026)

The upstream `riscv-arch-test` project currently documents ACT4 as a profile-oriented certification flow. It requires a UDB DUT configuration, DUT-specific `rvmodel_macros.h`, a linker script, and execution of generated ELF tests on the user's own DUT/testbench. The framework uses Sail to derive expected results. ACTs are explicitly not a replacement for additional processor verification.

The project's selected instruction profile is **not an existing complete certification profile**:
- It contains 39 selected RV32I instructions but excludes FENCE. Therefore it must not be configured or advertised as full RV32I.
- It includes all eight RV32M arithmetic instructions.
- It includes six Zicsr register/immediate operations, but only a restricted machine-mode CSR/trap implementation.
- It does not implement the broader extensions and platform/privileged requirements of the published RVI20 or MC100 profile summaries.

Consequently:
1. Do not claim ACT certification, a complete ACT profile run, or full RV32I/RV32IM compliance.
2. A future **non-certification, exploratory** ACT4 run may select individual unprivileged test files whose `TEST_CONFIG` requirements are met, beginning with RV32M and the implemented non-FENCE RV32I instructions. Every candidate file must be checked for prerequisites and environment assumptions before compilation.
3. Do not claim the full RV32I suite is applicable while FENCE is absent. Do not run the full privileged suite as if the core implemented the complete machine-mode architecture; CSR masks, counters, interrupt behavior, and trap environment require per-test review.
4. ACT4 setup is substantial (toolchain, Python/Ruby/UDB, Sail, UDB configuration, macros, linker script, and a test execution adapter). It should be a separate gated task after trace and memory-map contracts are stable.
5. Passing a selected ACT test subset is only supplementary evidence; it is not certification.

Upstream references:
- ACT repository and framework requirements: https://github.com/riscv/riscv-arch-test
- Certification Test Plan (draft): https://riscv.github.io/riscv-arch-test/ctp.html
