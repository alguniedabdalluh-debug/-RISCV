# RISC-V Graduation Project

## Approved design target

- 32-bit single-cycle RISC-V processor in SystemVerilog.
- Selected profile: 53 instructions = 39 selected RV32I instructions (FENCE excluded), eight RV32M instructions, and six Zicsr operations.
- MRET is an additional machine-control instruction and is not counted in the 53.
- Intel Quartus is the intended FPGA toolchain.
- The FPGA board and exact device are not yet selected.

## Project reference library

A consolidated Arabic-first engineering library is available in [مشروع RISC](مشروع%20RISC/README.md). It contains the approved architecture scope, core datapath/interface reference, verification results, ISA/CSR policy notes, FPGA feasibility decisions, engineering audit log, and standalone copies of both CSV matrices. The library is maintained on the active Draft verification branch; it does not imply that the PR chain is merged or that physical FPGA implementation is complete.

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

The active PR #12 verification branch passed all seven GitHub Actions jobs in [run #47867138948](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47867138948), on tested head `d87e47deb0d243ea67b7b41a745ac71ac28303bb`.

- Full-core self-checking Icarus stress: **190,000 ALU results** (10,000 vectors for each of ten R-type and nine I-type operations) and **100,000 RV32M results** (12,500 operand pairs for each of eight operations).
- Random decoder/X-safety fuzz: **10,000 deterministic 32-bit instruction words**; no X/Z propagation was detected on checked decode/control/data outputs or machine/GPR state, x0 remained zero, and exception/illegal-instruction paths suppressed writes.
- Booth unit/reference: **401,024 signedness comparisons** (100,256 operand pairs × four signedness modes).
- Direct DUT/Sail 0.13.1 tandem: **26,238 matching instruction events**; the generated DII corpus now asserts all 53 selected instruction encodings are present; MRET is tested separately.
- Direct DII random coverage: 512 seeded ALU/M instructions across four seeds; 2,048 operand pairs × six branch conditions; 1,024 unique memory addresses and 1,024 distinct nonzero payloads across 16 pages and both halves of 64 KiB.
- EndOfTrace reset: **2,058 instruction events**; the reset probe rereads all 1,024 memory locations written during stress and requires zero, along with PC/order, GPR and CSR reset checks.
- Library integrity guard: **10 files**, 53 instructions, 85 validation rows, synchronized source/library CSV matrices and all internal README links resolved.
- The same CI run passed Verilator lint, Yosys structure/no-latch checks, FPGA demo system simulation, Sail retirement-trace replay, and the Booth CSA sum-preservation invariant.

These are deterministic, bounded simulation and structural checks. They do not exhaust all 32-bit encodings/operand combinations, prove the whole core formally, or constitute official ACT certification or an upstream TestRIG vengine result. The DII adapter does not inject asynchronous interrupts; separate local interrupt regressions verify MEIE/global-MIE masking and MRET behavior.

## FPGA implementation blocker

The current single-cycle core and demo wrapper use combinational instruction/data-memory reads. Intel MAX 10 M9K and Cyclone IV M9K embedded memories support fully synchronous SRAM and do **not** support asynchronous unregistered memory inputs ([MAX 10 guide](https://docs.altera.com/r/docs/683431/current/max-10-embedded-memory-user-guide/intel-max-10-embedded-memory-operation-modes?contentId=xqYpBW5UP4pS496i79iq0Q), [Cyclone IV handbook](https://cdrdv2-public.intel.com/654744/cyiv-51003.pdf#page=7)). Therefore the 64 KiB asynchronous data RAM must not be assumed to infer into M9K while preserving the current timing contract. The physical memory choice remains open in [ADR-002](docs/ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md) and [Issue #13](https://github.com/alguniedabdalluh-debug/-RISCV/issues/13).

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

The active review chain is PR #8 → PR #10 → PR #11 → PR #12. All remain Draft and unmerged; PR #12 is the latest full-verification branch stacked on the prior hardening and test changes. Historical PRs #1–#7 are earlier development tracks, not a substitute for reviewing this current chain. Passing CI does not establish board readiness, full-core formal proof, official ACT certification, or full ISA compliance.
