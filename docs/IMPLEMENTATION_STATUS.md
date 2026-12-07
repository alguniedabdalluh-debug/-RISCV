# Implementation status — 2026-12-07

## Latest completed verification run

The latest completed CI run that has a captured, fully successful seven-job result is [run #47372653230](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47372653230), on exact tested SHA `da87f4889d0724150196d334e2a69fbfae6fcb1f`. The run completed with **7/7 jobs successful**.

Evidence captured from that run:

- Exact ISA scope guard: **53 unique instructions** — 39 selected RV32I, 8 RV32M, 6 Zicsr; FENCE excluded and MRET outside the count.
- Full-core RV32I ALU random regression: **190,000 result checks**, 10,000 vectors for each of ten R-type and nine I-type operations.
- Full-core RV32M regression: **100,000 result checks**, 12,500 operand pairs for each of the eight RV32M operations.
- Decoder known-state fuzz: **10,000 deterministic random 32-bit instructions**; no X/Z on monitored decode/control/data/state paths and no write side effects on faulting/illegal instructions.
- Booth independent arithmetic/reference checks: **401,024 comparisons** across four operand signedness combinations.
- Direct DUT/Sail 0.13.1 DII tandem: **26,238 matching execution events**.
- Direct DII randomized coverage: 512 ALU/M instructions across four fixed seeds; 2,048 operand pairs × six branch conditions; 1,024 unique memory word addresses and 1,024 distinct nonzero payloads; a 2,058-event EndOfTrace reset probe reread every written memory word and confirmed zero.
- CI jobs passed: Icarus simulation, Sail RVFI-DII replay, direct DUT/Sail tandem, Verilator lint, Yosys structural/no-latch, FPGA demo system, and Booth CSA invariant.

PR #12 is still Draft and unmerged. The verified RTL baseline was not changed by the later library/documentation commits. A newer head must be treated as unverified until its own exact-SHA CI run completes successfully.

## Physical FPGA blocker — memory interface feasibility

The core and demo currently require combinational instruction/data-memory reads. The demo instantiates 16,384 × 32-bit data RAM (524,288 bits / 512 Kib) plus a 256 × 32-bit instruction ROM (8,192 bits); total raw memory arrays are 532,480 bits (520 Kib), before additional implementation overhead.

Intel MAX 10 M9K and Cyclone IV M9K blocks both implement fully synchronous SRAM and do not support asynchronous/unregistered memory inputs. The two board candidates reviewed so far—DE10-Lite (MAX 10 10M50) and DE0-Nano (Cyclone IV EP4CE22)—therefore share this issue. The async-read arrays must not be assumed to infer into M9K while preserving the current single-cycle interface.

This is documented in [ADR-002](ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md) and tracked by [Issue #13](https://github.com/alguniedabdalluh-debug/-RISCV/issues/13). The open options are: reduce the physical demo RAM to a fitted logic-based memory; use a suitable external asynchronous SRAM after verifying actual board connectivity; or explicitly approve a latency-aware memory/core interface change. SDRAM requires a controller and latency handling and is not a drop-in replacement.

DE10-Lite has a vendor-listed base price of USD 140 before shipping. DE0-Nano is listed at USD 108 (USD 87 academic) but the current vendor order page shows both kits out of stock with expected availability on 2027-01-15. Yemen shipping is unverified for both. No board is selected.

## Architecture baseline
- 32-bit RV32 single-cycle SystemVerilog core.
- Selected profile: 53 instructions = 39 selected RV32I (FENCE excluded), 8 RV32M, 6 Zicsr.
- MRET is an additional machine-control instruction and is not counted in the 53.
- No FPGA board/device is selected; no Quartus device fit or TimeQuest timing closure is claimed.

## Booth multiplier feature branch
- Branch: `feature/booth-radix4-multiplier`.
- New unit: `rtl/rv32m_booth_radix4.sv`.
- Integrated into MUL, MULH, MULHSU, and MULHU in `rtl/rv32im_zicsr_singlecycle_core.sv`.
- Uses 17 radix-4 modified Booth groups, independently selectable A/B signedness, a balanced six-level carry-save reduction tree, 68-bit internal rows, and a 64-bit product.
- Remains fully combinational to preserve the single-cycle architecture. The divider is unchanged and remains a separate timing risk.
- Directed/random unit test: 256 directed operand pairs plus 100,000 seeded-random pairs, all four signedness combinations = 401,024 checks.
- Verified GitHub Actions run [47020558171](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47020558171): Icarus, Verilator, Yosys, and waveform conversion jobs all passed.
- Icarus core-level RV32M integration test passed 1,600 results over 200 operand pairs; standalone Booth RTL passed 401,024 checks.
- Verilator Booth simulation independently passed 401,024 checks; strict core lint passed without RTL warnings.
- Yosys generic synthesis: 9,842 generic cells for Booth and 40,939 cells in the core hierarchy; structural check reported 0 problems and no inferred latches.
- GTKWave VCD→FST→VCD conversion and signal-name checks passed. This is not a claim of manual GUI waveform review.
- Yosys maps the current combinational arrays and register-file array into registers; device-specific resource cost still needs measurement.
- Waveform and synthesis report artifacts are attached to the successful GitHub Actions run.

## Remaining engineering gates
- Only the Booth carry-save sum-preservation invariant has been formally proved; no full multiplier equivalence or full-core formal proof has been established. No official RISC-V ACT run yet.
- The Sail trace-replay path covers 45 smoke events (including six Zicsr operations) and 70 extended RV32I events. A separate direct DUT/Sail DII path has a deterministic 397-instruction campaign plus an 8-instruction EndOfTrace reset probe; this is substantial bounded coverage, not a single exhaustive full-profile proof.
- Current directed/random test suites are not exhaustive.
- No Quartus Analysis & Synthesis, Fitter, TimeQuest, timing closure, device utilization, or Fmax report; board/device and timing constraints are not selected.
- No physical FPGA programming or board-level bring-up.
- Divider and multiplier combinational paths may dominate timing.
- Asynchronous-read memory interfaces may not infer embedded block RAM on the final device.
- PR #8 remains a draft and must not be merged as a final release until these gates are reviewed.

## Reference policy
The project's Harris & Harris material, Single-Cycle lecture/lab, architecture decision, instruction matrix, and project audit guide the design. Ibex, CORE-V, RISC-V ACT/Sail, Icarus, Verilator, GTKWave, and Yosys/nextpnr are reference projects/tooling; external RTL is not copied wholesale.

## FPGA demo integration branch
- Branch: `feature/fpga-demo-system`, based on the Booth feature branch; PR #3 remains unchanged and unmerged.
- Added configurable core reset vector parameter (default 0 for backwards compatibility).
- Added platform-neutral top-level with 256 x 32-bit instruction ROM and 16K x 32-bit data RAM (64 KiB), mapped from 0x80000000 by default.
- Added demo firmware and a self-checking system testbench for arithmetic, SW/LW, reset vector, register reset, and RAM retention.
- Added Quartus .qpf/.qsf starter project without guessing FPGA device, pin assignments, I/O standards, or clock constraints.
- Latest complete CI evidence for this branch's RTL/test baseline: [run #441](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47154434104), commit `f9d7ffbb97cafb65e41f42229a048a2d7d50b9ac`, all seven jobs passed (Icarus regression, Verilator lint/stress, Yosys structural checks, direct Sail/DII tandem, CSA invariant proof, FPGA demo simulation, and captured-trace Sail replay).
- The FPGA demo firmware contains 19 words: 18 retired RV32I instructions followed by a self-loop. It checks arithmetic, SW/LW at word 16, the final RAM word, initialized byte/halfword lane updates at word 0, reset vector, x0, retirement reset, and RAM retention.
- The demo testbench passed with Verilator; the top-level Yosys structural check reported zero problems and no inferred latches.
- The extended RV32I testbench now models 16,384 words (64 KiB) at 0x80000000 and exercises the first, middle, and final words, including byte/halfword accesses at 0x8000FFFC. Sail matched 70 extended events. This is directed boundary coverage, not random coverage of every address.
- The original Sail integration replays DUT-captured traces. A separate simulation-only DUT-side DII endpoint and Verilator TCP server now inject instructions directly and compare 88-byte DUT execution packets against Sail 0.13.1. It is not the upstream TestRIG vengine and is not ACT certification.
- PR #5 remains Draft and unmerged. Quartus Analysis & Synthesis, Fitter, TimeQuest, device timing, .sof generation, and physical board tests remain unperformed.


## Direct DUT RVFI-DII tandem branch
- Branch: `feature/test-rig-dii-endpoint`, based on `feature/fpga-demo-system`.
- Added `rtl/rv32_dii_endpoint_top.sv` as a simulation-only endpoint; it accepts one injected 32-bit instruction and runs the core for one clock.
- Added `sim/dii/rv32_dii_server.cpp`, a localhost TCP server that implements the 8-byte DII command receive and 88-byte execution response send.
- Added `scripts/dii_tandem_check.py`, which sends identical instructions to the DUT and Sail 0.13.1 and compares PC, instruction, rd write, memory, trap/halt/interrupt packet fields. Because Sail 0.13.1 does not populate source fields in its DII v1 packet, DUT rs1/rs2 values are checked against a scoreboard built from Sail-validated prior rd results.
- GitHub Actions run [#441](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47154434104), RTL/test commit `f9d7ffbb97cafb65e41f42229a048a2d7d50b9ac`, passed all seven CI jobs.
- The direct tandem program passed 441 instructions: 19 directed R/I RV32I ALU operations, all eight RV32M operations and arithmetic corner cases, all six Zicsr operations, all six branches both taken and not taken, JAL/JALR/LUI/AUIPC, 128 seeded random ALU/M operations, 64 store/load round trips across 16 RAM pages and both halves, plus four synchronous trap/MRET scenarios (instruction-address misalignment, illegal instruction, EBREAK, ECALL).
- Random seed: `0x0D11C0DE`. Memory immediate generation is bounded to the signed 12-bit range and access-size alignment. Sail's compressed extensions are disabled through a pinned configuration override so the reference uses IALIGN=32 like the DUT. The emitted Sail ISA string also advertises extensions beyond the DUT's selected RV32I/RV32M/Zicsr profile; the generated tandem stream tests only the selected subset.
- The 138-instruction EndOfTrace probe checked reset PC and independent DII event order, GPR state, `mscratch`, zeroed first/middle/final firmware RAM words, and all 64 distinct non-zero words written during the DII memory stress (including 0x8000FFFC). All reread as zero. The endpoint clears all 16,384 RAM words on EndOfTrace.
- Icarus logs include non-fatal `@*` array-sensitivity notices; the strict Verilator `-Wall` lint job passes. This is not a warning-free toolchain claim.
- The endpoint is simulation-only and is not included in the FPGA synthesis source set. This verification does not claim external TestRIG vengine or ACT certification.
- Direct DII verification extension is tracked by Draft PR [#6](https://github.com/alguniedabdalluh-debug/-RISCV/pull/6), based on `feature/fpga-demo-system`; it is still open and unmerged.
- The DII endpoint is a simulation-only harness, separate from the FPGA top. Its interrupt packet flag remains zero because this adapter does not inject asynchronous interrupts. Data-misalignment policy is covered by local trap tests, not compared against Sail's default EEI that permits misaligned scalar accesses. The external TestRIG vengine and official ACT certification remain unrun.


## External interrupt mask regression — verified
- Added `tb/tb_interrupt_mask.sv` and wired it into the Icarus CI suite.
- The test programs `mtvec`, `mie`, and `mstatus` through real instructions; verifies that global `mstatus.MIE=0` masks a synchronized external interrupt; enables MIE while the request is pending; checks direct-mode trap entry, `mepc`, `mcause`, MIE/MPIE/MPP stacking; deasserts the request; and verifies synchronized deassertion, MRET return, and no spurious retrap.
- GitHub Actions run [#444](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47189101624), commit `8a53d0b0b78d02b9aa8725874b534baa75b01a02`, passed all seven jobs: Icarus simulation, Verilator lint/stress, Yosys structural check, FPGA demo simulation, direct DUT/Sail tandem, Sail trace replay, and CSA invariant proof.
- The new test emitted: `PASS: external IRQ synchronization, global masking, trap stacking, deassertion, and MRET`.
- This is a verification-only change; no processor RTL was modified. The test covers a focused interrupt scenario, not exhaustive interrupt/privilege verification.

## CSR write-intent correction — verified in CI #475
- A code review found a Zicsr architectural defect: CSRRS/CSRRC register-source write intent was incorrectly derived from the source register value (`a != 0`) rather than the encoded source register index. A nonzero source register containing zero must still request a CSR write; this distinction matters for read-only CSR access traps.
- RTL is corrected to derive CSRRS/CSRRC write intent from `rs1 != x0`. The same encoded field is the zimm value for immediate forms.
- Added `tb/tb_zicsr_write_intent.sv`: positive controls verify x0/zimm=0 suppress writes to read-only `mcycle`; negative tests verify CSRRS/CSRRC with `rs1=x3` and `x3=0` against all four read-only user counter aliases, plus CSRRSI/CSRRCI with nonzero zimm, raise illegal-instruction traps without destination-register or memory side effects.
- Added the test to the Icarus CI workflow. GitHub Actions run #475 passed all seven jobs on the exact tested commit.
## Mandatory machine identification CSRs — verified in CI #475
- A second ISA audit found that the machine identification CSRs were absent from the implemented-address decode. The current privileged specification requires `misa`, `mvendorid`, `marchid`, `mimpid`, and `mhartid` to be readable; zero is permitted for the unimplemented/non-commercial identification fields, and `misa` may be exposed as all-read-only zero.
- The CSR read path now exposes `misa` as hardwired zero, and returns zero for `mvendorid`, `marchid`, `mimpid`, and `mhartid`. Writes to the hardwired-zero WARL `misa` are accepted and ignored; the ID registers retain read-only protection from their CSR address encoding.
- Added `tb/tb_mandatory_machine_csrs.sv` to verify all five reads, legal ignored write to `misa`, illegal write to `mhartid`, trap metadata, and no unintended side effects.
- Added the regression to Icarus CI. Verified in CI #475 on the exact tested PR-head commit.
## MIP field-level write behavior — verified in CI #475
- A focused privileged-ISA review found that treating all writes to `mip` as illegal was too strict. The CSR is accessible, while individual bits such as machine external interrupt pending (MEIP) are read-only and reflect hardware/platform state.
- The core now accepts CSR writes to `mip` but ignores them in this platform profile: MEIP remains driven by the synchronized external interrupt input and unimplemented interrupt-pending fields remain zero.
- Added `tb/tb_mip_write_permissions.sv` to verify legal CSRRW/CSRRS/CSRRC/CSRRSI/CSRRCI writes to the read-only field view, no traps, and that software attempts to clear/set MEIP do not change the hardware-driven interrupt indication.
- Added the test to Icarus CI. Dedicated regression passed in CI #475.
## Machine counter CSR access — verified in CI #475
- The core previously exposed only the read-only user counter aliases (`cycle/cycleh/instret/instreth`) while omitting their machine-level writable CSRs.
- The RTL now implements `mcycle` at `0xB00`, `mcycleh` at `0xB80`, `minstret` at `0xB02`, and `minstreth` at `0xB82`; RV32 writes update the selected 32-bit half. User aliases `0xC00/0xC80/0xC02/0xC82` remain read-only.
- Explicit writes to `minstret`/ `minstreth` take precedence over the automatic retirement increment on that same edge; otherwise the counter increments on each successfully retired instruction. `mcycle` increments each active clock, with explicit writes taking precedence for the addressed half.
- Added `tb/tb_machine_counters.sv` to test all four writable halves, user read-only aliases, counter values, automatic increment behavior, and absence of unintended traps/side effects. Added the test to Icarus CI.
- Verified in CI #475 on the exact tested PR-head commit.
## Current ratified privileged-ISA mconfigptr compliance — verified in CI #475
- The active specification baseline is being pinned to the RISC-V Ratified Specifications Library release v20260120 (Machine ISA 1.13; Unprivileged ISA RV32I 2.1, M 2.0, and Zicsr 2.0). The 20260120 privileged release preserves the Machine ISA 1.13 requirements from v20250508.
- The Machine Configuration Pointer CSR `mconfigptr` (address `0xF15`) is required to be implemented and may return zero when no configuration data structure is published. The CSR is read-only.
- RTL now exposes `mconfigptr=0`, recognizes it as a supported CSR, and relies on its read-only address encoding to trap on write attempts.
- `tb/tb_mandatory_machine_csrs.sv` now checks legal zero-valued reads and an illegal write attempt to `mconfigptr`, in addition to the five machine identification CSRs and MISA behavior.
- Dedicated regression passed in CI #475 on the tested PR head.


## Memory access-fault support — verified in CI #477
- Core inputs `imem_access_fault` and `dmem_access_fault` now allow the platform memory controller to report failed transactions.
- Instruction fetch/load/store faults trap with causes 1/5/7 and update `mtval` with the faulting PC/effective address. Faults suppress architectural writes; alignment and illegal-decode priority is covered by the new directed test.
- The FPGA demo wrapper detects addresses outside its mapped windows. The DII endpoint keeps instruction injection fault-free and detects out-of-range data accesses.
- `tb_memory_access_faults.sv` passed all five scenarios in CI #477; all seven jobs passed on head `494b5bf241e9e5dc1e4039a127f4280f9bdc33e0`.
