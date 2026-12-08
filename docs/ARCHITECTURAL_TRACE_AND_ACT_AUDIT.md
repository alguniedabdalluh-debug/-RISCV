> **Historical ACT/architectural trace audit snapshot.** The early ACT applicability assessment below was written while the selected matrix contained 39 RV32I instructions and excluded FENCE. FENCE has since been added and the current matrix contains 40 RV32I + 8 RV32M + 6 Zicsr = 54 entries. This later addition does not create ACT certification or complete formal compliance. Refer to [current ISA baseline](ISA_BASELINE.md), [implementation status](IMPLEMENTATION_STATUS.md), and [latest handoff](PROJECT_HANDOFF_2026-12-08.md). The trace events and CI runs in this file remain historical evidence for their exact dated commits.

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

The monitor by itself is an observability/invariant layer, not an independent ISA oracle. The repository now additionally contains an independent Python architectural checker for the fixed smoke program and two Sail comparison paths: captured-trace replay and direct DUT/Sail RVFI-DII tandem execution. The monitor remains useful for checking event ordering, x0, retirement accounting, PC transitions, and suppression of ordinary side effects on synchronous traps; it does not independently establish the semantic correctness of arbitrary instruction streams.

## Reference-model selection

Sail RISC-V is the preferred independent semantic reference. The upstream project describes Sail as a formal ISA specification adopted by RISC-V International and provides a runnable `sail_riscv_sim` executable for ELF programs. Its model supports configurable ISA/platform behavior and trace facilities. Pin a specific Sail release/commit and configuration in the repository before relying on its output; do not silently follow a moving branch.

Useful upstream references:
- Sail RISC-V: https://github.com/riscv/sail-riscv
- Sail model overview and executable simulator instructions: https://github.com/riscv/sail-riscv#using-the-sail-risc-v-specification

The core has a Harvard combinational-memory testbench contract rather than a standard bus or complete RVFI interface. A testbench trace normalizer and a simulation-only direct DII wrapper have therefore been added rather than claiming that the core itself exposes standard RVFI pins. The wrapper is a project-specific tandem adapter; it is not the external TestRIG vengine.

## ACT4 applicability assessment (3 December 2026)

The upstream `riscv-arch-test` project currently documents ACT4 as a profile-oriented certification flow. It requires a UDB DUT configuration, DUT-specific `rvmodel_macros.h`, a linker script, and execution of generated ELF tests on the user's own DUT/testbench. The framework uses Sail to derive expected results. ACTs are explicitly not a replacement for additional processor verification.

The project's selected instruction profile is **not an existing complete certification profile**. At the time of this archived audit it contained 39 selected RV32I instructions and excluded FENCE. FENCE has since been implemented and the current matrix is 54 entries; this does not create an ACT certification profile or resolve the restricted privileged/environmental requirements.
- It includes all eight RV32M arithmetic instructions.
- It includes six Zicsr register/immediate operations, but only a restricted machine-mode CSR/trap implementation.
- It does not implement the broader extensions and platform/privileged requirements of the published RVI20 or MC100 profile summaries.

Consequently:
1. Do not claim ACT certification, a complete ACT profile run, or full RV32I/RV32IM compliance.
2. A future **non-certification, exploratory** ACT4 run may select individual unprivileged test files whose `TEST_CONFIG` requirements are met, beginning with RV32M and the implemented non-FENCE RV32I instructions. Every candidate file must be checked for prerequisites and environment assumptions before compilation.
3. Do not claim the full RV32I suite or ACT certification based only on the current FENCE addition; review the exact profile, privilege, environment and test prerequisites before considering ACT files. Do not run the full privileged suite as if the core implemented the complete machine-mode architecture; CSR masks, counters, interrupt behavior, and trap environment require per-test review.
4. ACT4 setup is substantial (toolchain, Python/Ruby/UDB, Sail, UDB configuration, macros, linker script, and a test execution adapter). It should be a separate gated task after trace and memory-map contracts are stable.
5. Passing a selected ACT test subset is only supplementary evidence; it is not certification.

Upstream references:
- ACT repository and framework requirements: https://github.com/riscv/riscv-arch-test
- Certification Test Plan (draft): https://riscv.github.io/riscv-arch-test/ctp.html


## First independent reference checker (fixed smoke program)

The 43-event program in `tb_top.sv` is now checked by `scripts/retirement_reference_check.py`. This is a separate Python interpreter that decodes each instruction word from the captured trace and advances its own architectural state:
- 32 integer registers with x0 hardwired to zero;
- little-endian byte-addressed data memory for SW/SB/SH and LW/LBU/LHU;
- the implemented multiply/divide/remainder operations exercised by this test;
- the two CSR states exercised by this test (`mstatus` and `mscratch`), including the current core's implemented mstatus writable mask and hardwired MPP bits.

For each of the 43 rows it compares PC, next PC, destination register, write enable/value, effective/aligned memory address, memory read/write data, byte strobes, CSR address/old/new values, and sampled mstatus. It also checks every fetched instruction against a separate golden PC-to-instruction map for the expected executed path, so a corrupted instruction fetch cannot become its own oracle input. Unsupported encodings fail closed. Four negative controls mutate the fetched instruction, a register result, next PC, and store byte-enable field; each corrupted trace must be rejected.

This establishes an independently coded architectural oracle for **this fixed smoke program only**. It is not a complete ISA reference model and must not be described as Sail, ACT, random differential testing, or full-core verification.

The trace monitor now uses a monotonically increasing `event_seq` independent of `retired_count`, because traps are observable instruction-boundary events but do not increment `minstret`. It also checks that each prior event's predicted next PC equals the PC sampled at the next event. The same monitor is attached to the trap/CSR regression with reset-aware accounting, so synchronous trap and interrupt entries exercise the side-effect suppression checks across repeated DUT resets.


## Sail RVFI-DII differential evidence

The first bounded Sail tandem check passed in CI run [47028816766](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47028816766). Sail 0.13.1 received the first 23 sequential DUT smoke instructions through RVFI-DII v1 and matched instruction words, trap flags, destination addresses/values, and PC progression. The checked prefix includes all eight RV32M operations.

See [SAIL_RVFI_DII_INTEGRATION.md](SAIL_RVFI_DII_INTEGRATION.md) for the historical trace-replay stages, the later full 64 KiB directed memory trace, and the direct DUT/Sail DII endpoint. The initial 23-instruction arithmetic replay was only the first verification slice; the later bounded campaigns add branches/jumps, Zicsr, byte-lane memory, randomized ALU/M, and selected synchronous trap/MRET behavior.


## Sail RVFI-DII smoke-trace extension

Run [47029298885](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47029298885) passed the expanded 34-packet Sail replay. It compares the first 23 arithmetic instructions, then uses seven NOP fillers for the skipped memory section, followed by the taken BEQ, its target ADDI, LUI, and AUIPC. This validates the branch decision and PC-relative U-type result with explicit reset-PC normalization. It does not compare the skipped memory operations.

The separate 61-event extended RV32I testbench trace passed in Sail CI run [47029684535](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47029684535). The compared non-memory instructions cover ALU operations, all six branch conditions, JAL, JALR, LUI, and AUIPC. Load/store instructions are now compared against Sail using the byte-addressed RVFI-DII memory fields. The directed test touches three words at offsets 0x40, 0x44, and 0x48; full 64 KiB memory coverage and random memory tests remain open.


## Sail byte-lane memory evidence

Run [47030494094](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47030494094) passed all five CI jobs. The extended trace compared Sail and DUT byte addresses, read/write masks, read/write data, and loaded register results for the directed SW/SB/SH/LB/LH/LBU/LHU sequence. The testbench's aligned 32-bit bus data/strobes are normalized to RVFI-DII byte-addressed semantics.

Coverage is limited to three words in the testbench's 1 KiB data-memory array. It is not a full 64 KiB TestRIG memory test.


## Direct DUT/Sail DII completion snapshot — 3 December 2026

The repository now has a separate direct-injection path, distinct from captured
retirement-trace replay:

- `rtl/rv32_dii_endpoint_top.sv` accepts one host-injected instruction and
  executes it through the core at its current PC.
- `sim/dii/rv32_dii_server.cpp` sends the DUT's 88-byte RVFI-DII v1 execution
  packet over the same TCP connection that delivered the command.
- `scripts/dii_tandem_check.py` sends each instruction to the DUT and Sail
  0.13.1, compares the response fields, and checks DUT source-register data
  against an independently maintained scoreboard derived from Sail-validated
  prior destination results.
- The EndOfTrace command resets core architectural state and clears all 16,384
  words of the 64 KiB DUT RAM. The reset probe rereads the first, middle and
  final demo words, plus all 64 unique words written by the DII memory stress.
- The DII order counter is separate from `minstret`, because a synchronous
  trap is an execution event but does not increment the architectural
  retired-instruction counter. The endpoint reports `intr=0` because this
  DII test path does not inject asynchronous interrupts.

CI run [#441](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47154434104)
passed all seven jobs. Its direct tandem job matched 441 instruction events
and a 138-instruction EndOfTrace reset probe, including post-reset zero checks
for all 64 unique memory words written by the DII stress campaign. The DII stream includes all 19
selected RV32I register/immediate ALU operations, all eight RV32M operations,
all six Zicsr operations, branch/jump/U-type coverage, 128 seeded random ALU/M
instructions, 64 unique memory round trips over all 16 pages and both halves
of the 64 KiB region, and four synchronous trap/MRET scenarios.

Sail's compressed extensions are disabled for this comparison so its
instruction alignment matches the DUT's IALIGN=32. The emitted Sail ISA string
also advertises additional model extensions beyond the core's selected
RV32I/RV32M/Zicsr profile; those extra extensions are not exercised by this
stream. The stream does not compare
data-address-misaligned behavior because that behavior is environment-defined;
the DUT's chosen trap policy is checked separately in `tb_trap_csr.sv`.
This remains bounded verification, not exhaustive proof or certification.
