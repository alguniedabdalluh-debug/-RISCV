> This file describes `rv32_fpga_demo_top.sv`, the compact 64-word ROM/64-word RAM FPGA demonstrator. It is not the separate `rv32_mmio_i2c_demo_top.sv` wrapper, whose current defaults are 128 ROM words (66 initialized for I²C firmware) and 64 data RAM words. The demo/physical FPGA path is optional under the registration form; no Quartus fit or physical test is implied.

# FPGA demo system — compact RTL demonstrator

## Purpose

Compact board-neutral integration target for the 32-bit Single-Cycle RV32 core. Top-level ports: `clk`, active-low `reset_n`, `ext_irq`, and `led[7:0]`. PC and retirement count remain internal. LEDs are diagnostic indicators, not a calibrated heartbeat.

## Compact address map

Default `RESET_PC = 0x80000000`.

| Region | Address range | Capacity | Organization |
|---|---|---:|---|
| Instruction ROM | `0x80000000–0x800000FF` | 256 bytes | 64 × 32-bit |
| Data RAM | `0x80000000–0x800000FF` | 256 bytes | 64 × 32-bit |

ROM and RAM are separate Harvard memories sharing the same base address. Last valid data word starts at `0x800000FC`; first invalid byte address is `0x80000100`.

## Memory implementation

- Instruction/data reads remain combinational; writes occur on the rising edge with four byte strobes.
- `romstyle="logic"` and `ramstyle="logic"` direct Quartus to implement the arrays in regular logic cells instead of synchronous embedded RAM. See [Intel Quartus RAM/ROM style](https://docs.altera.com/r/docs/683283/18.1/quartus-prime-standard-edition-user-guide/ram-style-and-rom-style-for-inferred-memory).
- This avoids relying on M9K asynchronous-read behavior that the device blocks do not provide. It does not prove the full processor fits a specific FPGA.
- The 64-word depth is a compact physical-demo candidate. The old 16K-word / 64-KiB data RAM is not the physical default.
- Simulation-only DII and extended memory tests retain their independent 64-KiB model.
- ROM is NOP-initialized then loaded from `firmware/demo.hex`.
- Core reset resets CPU state but retains data RAM. External reset asserts asynchronously and releases through a two-stage synchronizer.
- Out-of-range accesses assert core access-fault inputs (fetch cause 1, load cause 5, store cause 7); invalid stores are suppressed.

## Firmware

19 words total: 18 retiring instructions and a self-loop at `0x80000048`. The program performs ADDI/ADD, SW/LW at word 16, tests the final valid word 63 at `0x800000FC`, then SB/LBU and SH/LHU lanes at word 0.

Expected state after 18 retirements:
- `x3=12`, `x4=12`, `x5=0`, `x6=0x800000FC`, `x7=12`.
- `x10=90`, `x12=0x000005A5`.
- RAM[0]=`0x05A55A0C`, RAM[16]=12, RAM[63]=12.
- PC=`0x80000048`.

## Testbench

`tb/tb_fpga_demo_top.sv` checks 64-word parameter values, asynchronous reset assertion, two-clock release, all 18 retirements, x0, arithmetic, word16 and word63 memory round trips, byte/halfword lanes, PC, GPR/counter reset, RAM retention, and timeout. Core access-fault priority and side-effect suppression remain covered by `tb/tb_memory_access_faults.sv`.

## Limits and Quartus gates

This change preserves the core's Single-Cycle memory contract and reduces the default demo memory footprint. It does not claim the selected FPGA can fit or meet timing. After exact board/device selection: run Quartus Analysis & Elaboration, Analysis & Synthesis (confirm logic memory mapping), Fitter, TimeQuest, inspect utilization/warnings/critical path/slack/Fmax, assign pins/I/O/clock constraints, generate `.sof`, then program and test a physical board. No board, Quartus fit, TimeQuest, .sof, or physical test is claimed yet.

See [ADR-002](ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md) and [ADR-003](ADR-003_COMPACT_ASYNC_LOGIC_MEMORIES.md).


## Historical exact-head verification evidence (CI #568)

GitHub Actions [run #47876573865](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47876573865) completed **7/7 success** on exact SHA `3a97bb1f9a8ffc3bb017487dde41c930c82a4565` (branch `feature/compact-memory-validation`). Jobs: Icarus simulation, FPGA demo system, direct DUT/Sail DII tandem, Yosys structural check, Verilator lint, Booth CSA invariant, and Sail RVFI trace replay.

Verified on this exact head:
- Historical CI #568 instruction guard: 53 entries (39 selected RV32I + 8 RV32M + 6 Zicsr) before FENCE was added. The current repository ISA matrix is 54 entries (40 RV32I including FENCE + 8 RV32M + 6 Zicsr); MRET remains outside the count.
- Full-core ALU: 190,000 checks; full-core RV32M: 100,000 checks.
- Decoder fuzz: 10,000 random 32-bit instruction words.
- Booth: 401,024 signedness checks.
- Direct DUT/Sail tandem: 26,238 matching instruction events plus 2,058 EndOfTrace/reset-probe events.
- FPGA compact demo: Icarus compile, Verilator build/run, and Yosys structural check passed. Firmware retired 18 instructions and checked word 16, final word 63 at `0x800000FC`, byte/halfword lanes, reset, and RAM retention.
- Historical CI #568 library guard: 11 required files and 85 validation rows at that older commit. These counts are not current; see the current validation matrix and RISC library guard.

This is simulation/lint/generic-structure evidence. It is **not** Quartus Analysis & Synthesis, Fitter, TimeQuest, a device utilization/Fmax report, a generated `.sof`, or physical board programming.
