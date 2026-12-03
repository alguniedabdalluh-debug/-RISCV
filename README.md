# RISC-V Graduation Project

## Approved design target

- 32-bit single-cycle RISC-V processor in SystemVerilog.
- Selected profile: 53 instructions = 39 selected RV32I instructions (FENCE excluded), eight RV32M instructions, and six Zicsr operations.
- MRET is an additional machine-control instruction and is not counted in the 53.
- Intel Quartus is the intended FPGA toolchain.
- The FPGA board and exact device are not yet selected.

## Current RTL and integration

The active synthesizable core is:

- `rtl/rv32im_zicsr_singlecycle_core.sv`: selected RV32I, RV32M, Zicsr, machine-mode trap/interrupt handling, and MRET.
- `rtl/rv32m_booth_radix4.sv`: combinational radix-4 Booth multiplier for MUL, MULH, MULHSU, and MULHU.
- `rtl/rv32_fpga_demo_top.sv`: board-neutral FPGA top with 256 x 32-bit instruction ROM and 16K x 32-bit data RAM (64 KiB) at 0x80000000.
- `firmware/demo.hex`: 18 retiring RV32I demonstration instructions followed by a stable self-loop.
- `tb/tb_fpga_demo_top.sv`: system test for arithmetic, word and byte-lane memory, final RAM word, x0, reset vector, retirement count, and memory retention.
- `RISCV_FPGA_Demo.qpf/.qsf`: Quartus starter project.

The FPGA top has only clock, active-low reset, external interrupt, and eight LED ports. PC and retirement counters are kept internal for testbench observation. The Quartus project intentionally has no device, pin, I/O-standard, or clock-period assignments until the exact board is selected.

## Historical verification snapshot

The following run is historical baseline evidence; consult `docs/VERIFICATION_RESULTS.md` and current pull-request CI for subsequent hardening changes.

**CI run #441: all seven jobs passed**

[GitHub Actions run #441](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47154434104), RTL/test commit `f9d7ffbb97cafb65e41f42229a048a2d7d50b9ac`, passed:

1. Icarus simulation and directed regression: 45-event smoke test, independent Python architectural oracle, four negative-control mutations, 1,600 RV32M results, 800 RV32I ALU results, trap/CSR/MRET/interrupt tests, all six Zicsr operations, and a 70-event extended RV32I trace.
2. Direct DUT/Sail RVFI-DII tandem: 441 matching injected instructions and a 138-instruction EndOfTrace reset probe. Coverage includes all selected R/I register/immediate ALU operations, all eight RV32M operations, all six Zicsr operations, branch/jump/U-type behavior, 128 seeded random ALU/M operations, 64 unique non-zero memory writes round-tripped over all 16 pages and both halves of 64 KiB, byte/halfword lanes covered, then all 64 words re-read as zero after EndOfTrace; four synchronous trap/MRET scenarios.
3. Verilator lint and independent Booth testbench.
4. FPGA demo system simulation and top-level structural check.
5. Yosys structural/generic synthesis checks.
6. Formal proof of the Booth carry-save reduction sum-preservation invariant.
7. Sail 0.13.1 replay of the existing captured retirement traces.

Booth multiplier evidence: 401,024 independent signedness comparisons (100,256 operand pairs x four signedness modes) passed in the Python reference and the Icarus/Verilator testbenches. The core-level RV32M integration regression passed 1,600 results over 200 operand pairs.

The direct DII endpoint is a simulation-only adapter, not the upstream TestRIG vengine. Sail 0.13.1 is run with compressed extensions disabled so its instruction alignment matches this 32-bit-only DUT. In run #441, Sail's emitted ISA string still advertised additional model extensions (including A/F/D/V and multiple Z/S extensions); the tested stream exercises only the selected RV32I/RV32M/Zicsr operations and the documented trap/MRET cases. This is not coverage of the extra extensions advertised by Sail. The DII adapter does not inject asynchronous interrupts; its DII interrupt flag remains zero. Data-address-misaligned behavior is checked locally because the RISC-V execution environment can permit or trap those accesses. Icarus emits non-fatal `@*` array-sensitivity notices in some RTL/testbench arrays; the separate strict Verilator `-Wall` lint job passes.

## Normative ISA baseline

The exact ratified specification snapshot, selected instruction profile, machine CSR policy, and unsupported-feature boundaries are pinned in [`docs/ISA_BASELINE.md`](docs/ISA_BASELINE.md). The active reference is RISC-V Ratified Specifications Library v20260120 (RV32I 2.1, M 2.0, Zicsr 2.0, Machine ISA 1.13).

## Latest verification snapshot

- PR #8 head `494b5bf241e9e5dc1e4039a127f4280f9bdc33e0` passed all seven GitHub Actions jobs in [CI #477](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47215443512).
- The run includes the new instruction/load/store access-fault regression, plus Icarus, Verilator, Yosys, FPGA-demo, formal CSA invariant, and Sail/DII checks.
- The five access-fault cases are local self-checking RTL scenarios; the bounded Sail/DII campaign continues to compare normal in-range memory operations and does not claim Sail equivalence for fault injection.
- The FPGA top reset-release synchronizer passed its separate system test in [CI #476](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47214027072).
- The project specification and repository ISA profile both target exactly 53 instructions: 39 selected RV32I instructions (FENCE excluded), eight RV32M instructions, and six Zicsr operations. MRET is an additional machine-control instruction and is not counted in the 53.

## Repository map

- `rtl/`: synthesizable CPU and FPGA wrapper RTL; simulation-only DII endpoint.
- `tb/`: directed, randomized, differential, trap/CSR, and system testbenches.
- `sim/dii/`: Verilator TCP server for direct RVFI-DII instruction injection.
- `scripts/`: independent arithmetic, retirement-oracle, Sail replay, and direct tandem checkers.
- `formal/`: Booth CSA sum-preservation invariant harness.
- `docs/`: architecture, instruction matrix, validation matrix, design audit, implementation status, and verification evidence.
- `.github/workflows/`: CI regression, lint, synthesis, formal invariant, FPGA demo, and Sail/DII tandem jobs.

## Important limitations and remaining gates

- FENCE is excluded; this project must not be described as complete RV32I/RV32IM compliance.
- Only the Booth CSA sum-preservation invariant has been formally proved. There is no full multiplier equivalence or full-core formal proof.
- Direct Sail/DII tests are bounded deterministic campaigns, not exhaustive state-space verification. The external TestRIG vengine and official RISC-V ACT certification have not been run.
- The FPGA memory reads are combinational. Do not assume embedded block-RAM inference; resource use and timing depend on the final device and Quartus implementation.
- No Quartus Analysis & Synthesis, Fitter, TimeQuest, device utilization, Fmax, timing closure, or .sof generation has been completed.
- No FPGA board has been selected or physically programmed. Board pinout, I/O standards, oscillator frequency, reset wiring, and interrupt-source policy remain open.
- The FPGA demo now asserts architectural access-fault traps for out-of-range instruction fetch/load/store transactions; no external bus wait/ready/retry or MMIO protocol exists.
- The multiplier and divider are combinational and may dominate the critical path.
- The custom DII endpoint is simulation-only and is deliberately excluded from the FPGA synthesis source set.

## Review branches

- `feature/booth-radix4-multiplier`: Booth multiplier implementation.
- `feature/fpga-demo-system`: board-neutral FPGA demo top and Quartus starter project; Draft PR [#5](https://github.com/alguniedabdalluh-debug/-RISCV/pull/5).
- `feature/test-rig-dii-endpoint`: direct DUT DII endpoint and Sail tandem verification extension; Draft PR [#6](https://github.com/alguniedabdalluh-debug/-RISCV/pull/6), targeting `feature/fpga-demo-system`.

PR #8 remains Draft/unmerged. Historical PRs #3, #5 and #6 are separate earlier development tracks; review the current PR #8 and its CI evidence before merging. PR #8 does not establish board readiness or full ISA certification.
