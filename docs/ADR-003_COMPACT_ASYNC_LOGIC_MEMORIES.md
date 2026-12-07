# ADR-003 — Compact asynchronous logic memories for the Single-Cycle FPGA demonstrator

- Status: Implemented in RTL; physical fit remains unverified.
- Date: 2026-12-07.
- Branch: `feature/compact-async-logic-memory`.
- Parent exact-head baseline: PR #12, SHA `566f20b06774b57029aed9800c7d31728dc83adb`, CI run #552 (7/7).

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

- CPU ISA, 53-instruction scope, and Single-Cycle core contract are unchanged.
- Physical demo data memory is 256 bytes, not 64 KiB. Addresses at or above `0x80000100` fault.
- ROM is 256 bytes; the current 19-word firmware fits.
- Combined ROM/RAM capacity falls from 532,480 bits to 4,096 bits. This excludes register file, CSR, ALU, multiplier, divider, and control logic.
- Logic mapping can still exceed a target's LE/ALM budget or fail timing.
- Yosys generic synthesis and CI simulation are not substitutes for Quartus Analysis & Synthesis, Fitter, or TimeQuest.

## Verification requirements

- Full core/53-instruction regressions remain green.
- FPGA test proves word 16 and word 63 round trips, byte/halfword lanes, reset release, and RAM retention.
- CI must pass on the exact new commit.
- Quartus must later confirm implementation, utilization, fit, timing, and warnings on the exact selected device.

## Reopen criteria

Reopen if the selected device cannot fit the complete core plus the compact memories, firmware exceeds 64 words, an appropriate external asynchronous SRAM is confirmed, or the project explicitly approves a latency-aware core/memory redesign. No physical fit, Fmax, programming file, or board test is implied.


## CI provenance

The compact-memory change is accepted only when all seven jobs pass on the exact final branch head. A successful run on the parent PR #12 commit is baseline evidence only and is not substituted for this change's CI result.
