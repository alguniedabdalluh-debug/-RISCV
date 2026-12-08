# ADR-003 — Compact asynchronous logic memories for the Single-Cycle FPGA demonstrator

- Status: RTL and CI verified on exact head; physical fit remains unverified.
- Date: 2026-12-07.
- Record type: historical compact-memory decision; remains applicable to the compact `rv32_fpga_demo_top` wrapper only.
- Current RISC-V ISA status: 54 matrix entries (40 RV32I including FENCE + 8 RV32M + 6 Zicsr); see `docs/ISA_BASELINE.md`.
- Branch: `feature/compact-async-logic-memory`.
- Parent exact-head baseline: PR #12, SHA `566f20b06774b57029aed9800c7d31728dc83adb`, CI run #552 (7/7).
- Compact-memory exact-head verification: CI #568, SHA `3a97bb1f9a8ffc3bb017487dde41c930c82a4565`, 7/7.

## Context

The Single-Cycle core requires combinational instruction and data reads. MAX 10 and Cyclone IV M9K embedded memories are synchronous and cannot be treated as drop-in asynchronous-read memories. The former FPGA demo used a 256-word ROM and 16,384-word (64-KiB) data RAM, creating a large potential logic implementation.

## Decision

1. Preserve the core RTL and its combinational memory interface.
2. Set the demo defaults to 64 × 32-bit ROM and 64 × 32-bit RAM (256 bytes each).
3. Apply Quartus `romstyle="logic"` and `ramstyle="logic"` to target regular logic rather than embedded synchronous RAM.
4. Keep the 64-KiB model in the simulation-only DII endpoint and extended verification benches; do not confuse it with the physical demo aperture.
5. Update firmware to test word 16, final valid word 63 at `0x800000FC`, and byte/halfword lanes.
6. Keep the exact FPGA board/device unselected. This is a memory-footprint reduction, not a claim of fit or timing closure.

Intel documents `logic` as implementing inferred ROM/RAM in regular logic cells: [Quartus RAM/ROM style](https://docs.altera.com/r/docs/683283/18.1/quartus-prime-standard-edition-user-guide/ram-style-and-rom-style-for-inferred-memory).

## Consequences

- This memory decision did not change the core's Single-Cycle memory contract. The then-current 53-entry ISA count was historical; FENCE was subsequently added, and the current matrix has 54 entries.
- Physical demo data memory is 256 bytes, not 64 KiB. Addresses at or above `0x80000100` fault.
- ROM is 256 bytes; the current 19-word firmware fits.
- Combined ROM/RAM capacity falls from 532,480 bits to 4,096 bits. This excludes register file, CSR, ALU, multiplier, divider, and control logic.
- Logic mapping can still exceed a target's LE/ALM budget or fail timing.
- Yosys generic synthesis and CI simulation are not substitutes for Quartus Analysis & Synthesis, Fitter, or TimeQuest.

## Verification results\n\nGitHub Actions [run #47876573865](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47876573865) completed **7/7 success** on exact SHA `3a97bb1f9a8ffc3bb017487dde41c930c82a4565` (branch `feature/compact-memory-validation`). Jobs: Icarus simulation, FPGA demo system, direct DUT/Sail DII tandem, Yosys structural check, Verilator lint, Booth CSA invariant, and Sail RVFI trace replay.

Verified on this exact head:
- Historical CI #568 guard: 53 entries (39 selected RV32I + 8 RV32M + 6 Zicsr) before FENCE was implemented. This is not the current ISA matrix; current total is 54 (40 RV32I including FENCE + 8 RV32M + 6 Zicsr).
- Full-core ALU: 190,000 checks; full-core RV32M: 100,000 checks.
- Decoder fuzz: 10,000 random 32-bit instruction words.
- Booth: 401,024 signedness checks.
- Direct DUT/Sail tandem: 26,238 matching instruction events plus 2,058 EndOfTrace/reset-probe events.
- FPGA compact demo: Icarus compile, Verilator build/run, and Yosys structural check passed. Firmware retired 18 instructions and checked word 16, final word 63 at `0x800000FC`, byte/halfword lanes, reset, and RAM retention.
- Historical CI #568 library guard: 11 required files and the then-current 53-entry/85-row snapshot. Current library inventory and matrix counts are checked by the refreshed guard and later CI.

This is simulation/lint/generic-structure evidence. It is **not** Quartus Analysis & Synthesis, Fitter, TimeQuest, a device utilization/Fmax report, a generated `.sof`, or physical board programming.
\n## Verification requirements

- Full core regression must use the current 54-entry baseline; historical CI #568 tested its then-current 53-entry state.
- FPGA test proves word 16 and word 63 round trips, byte/halfword lanes, reset release, and RAM retention.
- CI must pass on the exact new commit.
- Quartus must later confirm implementation, utilization, fit, timing, and warnings on the exact selected device.

## Reopen criteria

Reopen if the selected device cannot fit the complete core plus the compact memories, firmware exceeds 64 words, an appropriate external asynchronous SRAM is confirmed, or the project explicitly approves a latency-aware core/memory redesign. No physical fit, Fmax, programming file, or board test is implied.


## CI provenance

The compact-memory change is accepted only when all seven jobs pass on the exact final branch head. A successful run on the parent PR #12 commit is baseline evidence only and is not substituted for this change's CI result.
