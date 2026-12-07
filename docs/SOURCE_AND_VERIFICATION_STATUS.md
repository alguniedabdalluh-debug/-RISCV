# Source and verification status

Updated: 2026-12-07

## Latest completed exact-head CI — PASS 7/7

The latest full all-green verification is [GitHub Actions #47867138948](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47867138948), exact source head `d87e47deb0d243ea67b7b41a745ac71ac28303bb`, **7/7 jobs successful**.

- ISA guard: 53 unique operations (39 selected RV32I, 8 RV32M, 6 Zicsr); FENCE excluded; MRET outside the count.
- Full-core RV32I ALU: 190,000 results (10,000 vectors for each of ten R-type and nine I-type operations).
- Full-core RV32M: 100,000 results (12,500 operand pairs through each of the eight operations).
- Decoder known-state fuzz: 10,000 deterministic random 32-bit instructions; monitored control/data/address/state stayed known; x0 remained zero; faulting instructions had no register/CSR/memory side effects.
- Booth multiplier: 401,024 signedness comparisons.
- Direct DUT/Sail 0.13.1 DII tandem: 26,238 matching instruction events.
- Direct DII campaign: 512 random ALU/M instructions across four seeds; 2,048 random pairs × six branch conditions; 1,024 unique memory words and 1,024 distinct nonzero payloads; 2,058-instruction EndOfTrace reset probe reread all 1,024 words.
- DII corpus assertion confirmed all 53 selected instruction encodings are actually present; MRET is tested as additional control behavior.
- RISC library integrity CI assertion passed: 10 files, 53 instructions, 85 validation entries, synchronized source/library CSVs, and all local README links resolve.
- All jobs passed: Icarus, Verilator, Yosys, direct Sail/DII, Sail trace replay, FPGA demo, and Booth CSA invariant.

PR #12 and prerequisite PRs #8/#10/#11 remain Draft and unmerged. No RTL changes were made in the documentation/library sync after this tested head; any new head must be treated as unverified until its own CI completes.

## Active RTL

- `rtl/rv32im_zicsr_singlecycle_core.sv`: 32-bit single-cycle core, selected RV32I, RV32M, Zicsr, Machine-mode traps/interrupts, counters, and MRET.
- `rtl/rv32m_booth_radix4.sv`: combinational modified radix-4 Booth multiplier for MUL/MULH/MULHSU/MULHU.
- `rtl/rv32_fpga_demo_top.sv`: board-neutral FPGA demo with 256 × 32-bit instruction ROM, 16K × 32-bit data RAM, synchronized reset release, and explicit access-fault signaling.
- `rtl/rv32_dii_endpoint_top.sv`: simulation-only instruction-injection endpoint, excluded from FPGA synthesis.

## Project baseline

- 53 counted instructions: 39 selected RV32I (FENCE excluded), 8 RV32M, 6 Zicsr.
- MRET is additional Machine control, outside the 53.
- SystemVerilog; Intel Quartus is the intended FPGA tool.
- Board/device is not selected.
- The core currently requires combinational instruction/data read ports and synchronous byte-strobe writes.

## Direct DUT/Sail differential limits

The repository DII endpoint sends each injected instruction to the DUT and Sail 0.13.1 and compares execution packets. The current bounded campaign includes 26,238 matching events, randomized branch/memory/ALU coverage and synchronous trap/MRET cases. The endpoint leaves its asynchronous interrupt flag at zero; external interrupt behavior is covered by separate local tests for synchronizer, MEIE/global-MIE masking, trap stacking, MRET and deassertion/no retrigger.

The endpoint is a repository-owned simulation adapter, not the upstream TestRIG vengine. These are bounded deterministic tests, not exhaustive state-space proof or official RISC-V ACT certification.

## FPGA physical implementation blocker

The demo uses 16,384 × 32-bit data RAM (524,288 bits / 512 Kib) plus a 256 × 32-bit ROM (8,192 bits). Intel MAX 10 M9K and Cyclone IV M9K memories are synchronous and do not support asynchronous/unregistered memory inputs. Both reviewed candidate families therefore share a memory-latency mismatch with the current single-cycle combinational read interface.

See [ADR-002](ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md) and [Issue #13](https://github.com/alguniedabdalluh-debug/-RISCV/issues/13). No Quartus Analysis & Synthesis, Fitter, TimeQuest, utilization/timing closure, .sof generation or physical board programming has been performed. DE0-Nano is currently listed out of stock with estimated availability 2027-01-15; DE10-Lite has a vendor-listed USD 140 base price before shipping. Yemen shipping remains unverified and the all-in USD 140 budget is not proven for either board.

## Remaining verification boundaries

- Bounded simulation is not exhaustive across all 32-bit encodings/operand combinations.
- No full-core formal equivalence or full-core formal ISA proof exists.
- The formal proof remains limited to Booth CSA sum-preservation.
- No official RISC-V ACT certification or upstream TestRIG vengine run is claimed.
- No asynchronous interrupt injection in direct DII; local directed interrupt tests cover the single external MEIP input.
- No Quartus compile, Fitter, TimeQuest, programming file, or physical FPGA demonstration.
- No supervisor/user mode, PMP, MMU, cache, debug module, NMI, bus wait/ready-valid, timer/software interrupt controller, or external MMIO fabric is implemented.
- Multiplier and divider are combinational; target-device critical path and Fmax remain unknown.

## Review chain

- PR #8: CSR/MIP/counter/mandatory-CSR hardening.
- PR #10: direct Sail memory payload testing.
- PR #11: MEIE/global-MIE masking coverage.
- PR #12: full-core ALU/RV32M stress, decoder fuzz, DII expansion, and project library.

All remain Draft/unmerged pending explicit review and acceptance.
