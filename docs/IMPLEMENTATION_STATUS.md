# Implementation status — 2026-12-08

## Latest verified hardening candidate — PR #17 / CI #700 PASS 7/7

The subsequent documentation-synchronized branch head `803fe1ef42c3f422219e9619517edf2aa17ab82f` passed PR run [CI #701 — 7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971708245). CI #700 remains the exact RTL-hardening run; #701 verifies the later synchronized repository/documentation head.

- Tested audit-branch head: `4a1315b6e971838289a1d282456fe4ad5accf5f4` on `audit/engineering-audit-2026-12-08`.
- GitHub Actions #700: [7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971177199) on the PR #17 merge candidate targeting `feature/mmio-i2c-controller`.
- All seven jobs succeeded: Icarus simulation, Verilator strict lint, Yosys structural check, FPGA demo system, Formal Booth CSA invariant, direct DUT/Sail DII, and Sail RVFI-DII reference.
- Icarus retained the existing CPU/CSR/memory/decoder/Booth regressions and passed the expanded I2C protocol regression, including active-byte timeout recovery and a new divider-ceiling regression.
- Divider checks: 50 MHz/400 kHz → 62; 50 MHz/100 kHz → 249; 1 MHz/100 kHz → 4.
- The I2C firmware image is 66 words; `IMEM_INIT_WORDS` now separates initialized content from the 128-word ROM capacity. The prior short-image `$readmemh` warning is absent from the integration log.
- Integration still passes CPU → MMIO → I2C → sensor BFM → RXDATA → IRQ → ISR/W1C → MRET.
- The change remains in Draft PR #17. It is not merged into `feature/mmio-i2c-controller` or `main`.
- Questa execution, Quartus Analysis & Synthesis/Fitter/TimeQuest, SOF generation, board pin/electrical validation and physical sensor testing remain outstanding.

See [I2C hardening change log](ENGINEERING_CHANGELOG_2026-12-08_I2C.md) and [CI #700](`https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971177199`).


## Latest repository head — CI #671 PASS 7/7

- Exact tested branch head: `4cad0633ea20a1fdc9f2eab4bcb1e8b1174295c7` on `feature/mmio-i2c-controller`.
- GitHub Actions #671 / run `47953609231`: [7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47953609231).
- All seven jobs succeeded: Icarus simulation, strict Verilator lint, Yosys structural check, FPGA demo simulation, formal Booth CSA invariant, direct DUT/Sail DII tandem, and Sail RVFI-DII replay.
- Icarus confirms the approved 53-instruction matrix (39 selected RV32I + 8 RV32M + 6 Zicsr), 102 validation rows, synchronized CSV copies and internal README links.
- Standalone I2C protocol regression passed; generated 66-instruction firmware matched its source generator; CPU/MMIO/I2C/sensor BFM integration passed with sensor value `0x5A` written into `x5`, external interrupt service, W1C, and MRET.
- Last RTL-changing payload: `7bba5171672f4875fdb07d5ea5f517ccdcbff67a` (CI #626, 7/7). No RTL changed after this payload through CI #671.
- The branch remains separate from `main`; no device-specific Quartus fit, TimeQuest timing, SOF or physical sensor/board test is claimed.
- Full traceable assessment: [ENGINEERING_AUDIT_2026-12-08_AR.md](ENGINEERING_AUDIT_2026-12-08_AR.md).

## Latest RTL verified payload — 2026-12-08 — PASS 7/7

- Branch: \`feature/mmio-i2c-controller\`
- Exact head: \`7bba5171672f4875fdb07d5ea5f517ccdcbff67a\`
- GitHub Actions: [run #47941355536](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47941355536) — all seven jobs succeeded.
- Jobs: Icarus simulation, strict Verilator lint, FPGA demo system, Formal CSA invariant, direct DUT/Sail DII tandem, Yosys structural check, and Sail RVFI-DII reference.
- The processor core RTL remains unchanged by the I2C integration. New RTL is in \`rtl/i2c_master_mmio.sv\` and \`rtl/rv32_mmio_i2c_demo_top.sv\`.
- Standalone I2C test passed: masks/strobes, divider-zero rejection, configuration locks while BUS_ACTIVE, START/repeated START/STOP, seven-bit write/read address bytes, byte comparison, ACK/NACK, clock stretching, NACK and timeout status, IRQ W1C, BUSY-write rejection, 16 seeded bytes (seed C0FFEE17), and reset during byte transfer.
- CPU integration passed through the actual core data port and the peripheral's MMIO register map. The stateful sensor BFM returned 0x5A from sensor register 0x02 into x5. Machine external IRQ cause, ISR W1C, MRET, no spurious retrap, and bus release were checked.
- Firmware generator wrote 66 instructions and CI checked generated HEX against the checked-in image.
- I2C standalone and complete CPU/I2C waveforms are emitted under \`build/\` and included in the Icarus artifact.

### Defects found and fixed in this integration series
1. Byte-completion initially released SCL/SDA, which could break the transaction between bytes. The FSM gained ACTIVE_IDLE bus ownership and returns there after byte completion.
2. TARGET was programmed but not used; commands 5 and 6 now transmit the 7-bit address followed by W/R.
3. SCL/SDA input sampling was synchronized through two flops.
4. Verilator found unused upper bits from 32-bit shift/data registers; TX/RX data storage is now byte-wide while the MMIO read bus zero-extends.
5. A reset synchronizer signal was used as both async reset and sync data qualifier; a separate RAM write release signal removed SYNCASYNCNET.
6. Testbench sensor output needed net semantics rather than a procedurally initialized variable.
7. Strict lint/test stress exposed a dangling-else in TXDATA handling. Explicit begin/end now distinguish BUSY rejection from ignored unselected lanes.
8. The BUSY-write test was synchronized to a specific FSM bit cell, and VCD paths were moved into build/ for artifact retention.

A failed run is retained as defect evidence; the exact corrected head #626 passed all seven jobs. Do not erase the failed-run history or describe the earlier failing heads as clean.

### I2C release limits
The current v1 profile is a single-controller, seven-bit, nominal 100-kHz Standard-mode simulation design. It has no multi-controller arbitration/synchronization, ten-bit addressing, bus-clear recovery, FIFO/DMA, slave mode, SMBus PEC, independent tLOW/tHIGH programming, board-specific I/O pad wrapper, analog pull-up/rise-time evaluation, Quartus fit, TimeQuest, .sof, or physical sensor test. A BFM is not a physical sensor.

### Historical CI baselines
- #618 PASS 7/7 on SHA \`b2d82f0d47be677e6d66d90e6db2a6053200601e\`: first exact-head I2C integration and strict-lint reset cleanup.
- #615 PASS 7/7 on SHA \`d059ee70e023c9c2bdc7f69eef05e8d2a9384d00\`: first CPU/sensor/IRQ integration.
- #622 failed the strengthened I2C test and exposed the TXDATA dangling-else.
- #624 failed the first BUSY-write assertion before synchronization to a known FSM cell.
- #626 PASS 7/7 on the current exact head after correcting and rerunning the new tests.

## Historical compact-memory exact-head verification — PASS 7/7

GitHub Actions [run #47876573865](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47876573865) completed **7/7 success** on exact SHA `3a97bb1f9a8ffc3bb017487dde41c930c82a4565` (branch `feature/compact-memory-validation`). Jobs: Icarus simulation, FPGA demo system, direct DUT/Sail DII tandem, Yosys structural check, Verilator lint, Booth CSA invariant, and Sail RVFI trace replay.

Verified on this exact head:
- 53-instruction architecture guard: 39 selected RV32I + 8 RV32M + 6 Zicsr; FENCE excluded and MRET outside the count.
- Full-core ALU: 190,000 checks; full-core RV32M: 100,000 checks.
- Decoder fuzz: 10,000 random 32-bit instruction words.
- Booth: 401,024 signedness checks.
- Direct DUT/Sail tandem: 26,238 matching instruction events plus 2,058 EndOfTrace/reset-probe events.
- FPGA compact demo: Icarus compile, Verilator build/run, and Yosys structural check passed. Firmware retired 18 instructions and checked word 16, final word 63 at `0x800000FC`, byte/halfword lanes, reset, and RAM retention.
- Library guard: 11 required files, 53 instruction rows, 85 validation rows, synchronized source/library CSVs, and all README internal links resolve.

This is simulation/lint/generic-structure evidence. It is **not** Quartus Analysis & Synthesis, Fitter, TimeQuest, a device utilization/Fmax report, a generated `.sof`, or physical board programming.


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
