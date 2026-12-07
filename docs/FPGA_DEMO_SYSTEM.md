# FPGA demo system

## Purpose and scope

This is a board-neutral integration target for the selected single-cycle RV32 processor. It is intended to validate the processor, ROM/RAM connection, byte enables, reset vector, and a small executable firmware image before a specific FPGA board is selected.

The external FPGA top-level ports are intentionally limited to `clk`,
active-low `reset_n`, `ext_irq`, and `led[7:0]`. The PC and retirement
counter remain internal observability signals for simulation; they are not
exposed as 64 additional FPGA I/O pins. The eight LEDs display selected low
bits of the retirement counter and instruction PC. This is a diagnostic
display, not a clock-calibrated heartbeat.

- Core: `rtl/rv32im_zicsr_singlecycle_core.sv`
- Multiplier: `rtl/rv32m_booth_radix4.sv`
- Top-level: `rtl/rv32_fpga_demo_top.sv`
- Firmware: `firmware/demo.hex`
- System testbench: `tb/tb_fpga_demo_top.sv`
- Quartus starter project: `RISCV_FPGA_Demo.qpf/.qsf`

## Address map

Default `RESET_PC = 0x80000000`.

| Region | Address range | Capacity | Organization |
|---|---:|---:|---:|
| Instruction ROM | `0x80000000–0x800003FF` | 1 KiB | 256 × 32-bit words |
| Data RAM | `0x80000000–0x8000FFFF` | 64 KiB | 16,384 × 32-bit words |

The ROM and RAM are separate Harvard memories and intentionally share the same base address. The data memory is byte-addressed by the core; the external RAM interface uses a word-aligned address and four byte write strobes.

## Memory interface contract

- Instruction reads are combinational.
- Data reads are combinational.
- Data writes occur on the rising clock edge and honor each byte of `dmem_wstrb`.
- Stores are suppressed while the synchronized core reset is low.
- External `reset_n` asserts the reset asynchronously; its deassertion passes through a two-flop synchronizer and is released to the core only after two rising clock edges.
- Core reset resets the processor state but intentionally does not clear data RAM.
- Out-of-range instruction fetches assert `imem_access_fault`; the core raises instruction access-fault cause 1 and records the faulting PC in `mtval`.
- Out-of-range data reads return zero electrically but assert `dmem_access_fault`; valid loads/stores raise causes 5/7 and record the effective address in `mtval`. Faulting stores are suppressed, and misalignment/illegal-decode exceptions keep priority.

The current single-cycle core has no memory ready/valid or wait-state interface. The selected asynchronous-read contract is an open physical implementation blocker: Intel MAX 10 M9K and Cyclone IV M9K embedded memories support fully synchronous SRAM and do not support asynchronous unregistered memory inputs. This applies to both reviewed candidates: DE10-Lite (MAX 10) and DE0-Nano (Cyclone IV). Therefore this 64 KiB `dmem` array must not be assumed to infer into M9K blocks while preserving the current single-cycle behavior. See [ADR-002](ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md) and [Issue #13](https://github.com/alguniedabdalluh-debug/-RISCV/issues/13) for the open choices (smaller logic RAM, external asynchronous SRAM, or an explicitly approved latency-aware architectural change). The combinational read behavior must be preserved unless the core and its pipeline/control contract are redesigned. In particular, do not assume that the 64 KiB array will infer embedded block RAM: asynchronous read behavior may map to logic or MLAB resources. Resource use, Fmax, and timing are device- and Quartus-version-dependent and have not yet been measured.

## Demo firmware

The HEX file contains 19 words. The first 18 instructions retire; the final instruction is a self-loop at `0x80000048`.

| Word | Machine code | Instruction | Purpose |
|---:|---:|---|---|
| 0 | `80000437` | `LUI x8,0x80000` | Establish memory base |
| 1 | `00500093` | `ADDI x1,x0,5` | Operand A |
| 2 | `00700113` | `ADDI x2,x0,7` | Operand B |
| 3 | `002081B3` | `ADD x3,x1,x2` | Produce 12 |
| 4 | `04342023` | `SW x3,64(x8)` | Store at RAM word 16 |
| 5 | `04042203` | `LW x4,64(x8)` | Load word 16 |
| 6 | `FF420293` | `ADDI x5,x4,-12` | Check load result equals 12 |
| 7 | `80010337` | `LUI x6,0x80010` | Prepare upper RAM boundary |
| 8 | `FFC30313` | `ADDI x6,x6,-4` | Address last word, `0x8000FFFC` |
| 9 | `00332023` | `SW x3,0(x6)` | Store at last RAM word |
| 10 | `00032383` | `LW x7,0(x6)` | Read last RAM word |
| 11 | `05A00493` | `ADDI x9,x0,90` | Byte test value |
| 12 | `00342023` | `SW x3,0(x8)` | Initialize word 0 before partial writes |
| 13 | `009400A3` | `SB x9,1(x8)` | Write byte lane 1 |
| 14 | `00144503` | `LBU x10,1(x8)` | Read byte lane 1 unsigned |
| 15 | `5A500593` | `ADDI x11,x0,0x5A5` | Halfword test value |
| 16 | `00B41123` | `SH x11,2(x8)` | Write upper halfword |
| 17 | `00245603` | `LHU x12,2(x8)` | Read upper halfword unsigned |
| 18 | `0000006F` | `JAL x0,0` | Stable terminal loop |

Expected results after 18 retired instructions:

- `x3 = 12`, `x4 = 12`, `x5 = 0`.
- `x6 = 0x8000FFFC`, `x7 = 12`.
- `x10 = 90`, `x12 = 0x000005A5`.
- RAM word 0 = `0x05A55A0C`.
- RAM word 16 = `0x0000000C`.
- RAM word 16383 = `0x0000000C`.
- PC = `0x80000048`.

## System testbench coverage

`tb/tb_fpga_demo_top.sv` checks:

1. The active-low reset edge and configured reset vector.
2. x0 hardwiring and representative arithmetic results.
3. Word store/load at offset 64.
4. Access to the final word of the 64 KiB RAM.
5. Byte and halfword write strobes and unsigned loads.
6. Isolation between RAM word 0 and word 16.
7. PC after the 18-instruction program.
8. GPR and retirement-counter reset behavior.
9. Retention of RAM words 0, 16, and 16383 across core reset.
10. Asynchronous reset assertion and two-clock synchronous reset release.
11. Out-of-range instruction-fetch, load, and store access faults, including trap metadata and side-effect suppression.
12. A global simulation timeout.

## FPGA top-level I/O contract

| Direction | Port | Purpose |
|---|---|---|
| Input | `clk` | Board oscillator input; constrain only after confirming its frequency |
| Input | `reset_n` | Active-low reset; asynchronous assertion and synchronized two-clock deassertion before the core runs |
| Input | `ext_irq` | Optional active-high external interrupt request; synchronize/source policy must follow the core contract |
| Output | `led[7:0]` | Diagnostic status bits |
 
`pc_debug` and `retired_count_debug` are internal logic signals in the FPGA
top. The testbench reads them hierarchically, avoiding unnecessary external
pin assignments on boards with limited user I/O.

## Verification evidence and limits

The latest completed seven-job verification run [#47867138948](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47867138948), tested on PR #12 source head `d87e47deb0d243ea67b7b41a745ac71ac28303bb`, passed all seven workflow jobs. Its `fpga-demo-system` job rebuilt and ran this wrapper's self-checking system testbench with Verilator and passed the Yosys structural/no-latch check. The same run passed 190,000 full-core ALU results, 100,000 full-core RV32M results, 10,000 decoder known-state fuzz vectors, the 26,238-event direct Sail/DUT comparison, the exact 53-encoding DII corpus guard, Sail trace replay, Verilator lint, and the Booth CSA invariant.

On 2026-12-03, GitHub Actions run [#432](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47153682461), commit `0cb7cece05c50418f05cd2c9476e6f66a758dc42`, completed with all seven jobs successful. The FPGA demo-specific job compiled the SystemVerilog top and testbench with Icarus, built and ran the self-checking system simulation with Verilator, and passed the Yosys structural check with no latches or structural errors. The system test checks the 18 retired firmware instructions, word 0/16/final RAM values, byte/halfword lane operations, x0, reset vector, PC, retirement count reset, and retention of RAM data across core reset.

The same run also passed the Icarus core regression, Verilator lint and Booth simulation, Yosys synthesis/structure, the Booth CSA formal invariant, Sail trace replay, and the separate direct DUT/Sail DII tandem job. The DII adapter is simulation-only and is not in the FPGA synthesis source list.

These results are not a claim of full ISA certification. No official RISC-V ACT certification, complete RVFI implementation, full-core formal proof, or external TestRIG vengine run is claimed. No Quartus Analysis & Synthesis, Fitter, TimeQuest, device timing/utilization, generated .sof programming file, or physical board test has been performed. The board and FPGA device remain unselected.

## Quartus setup after board selection

1. Open `RISCV_FPGA_Demo.qpf`.
2. Select the exact FPGA part number under **Assignments > Device**.
3. Add pin assignments and I/O standards from the selected board's official manual.
4. Add a clock constraint using the confirmed oscillator frequency.
5. Run Analysis & Elaboration, Analysis & Synthesis, Fitter, and TimeQuest Timing Analyzer.
6. Review inferred memories, logic utilization, maximum clock frequency, slack, and warnings.
7. Generate the programming file only after the Fitter and timing results are acceptable.

No board/device, pinout, I/O voltage, or clock frequency is currently specified. Therefore the QSF intentionally omits device and pin assignments. No Quartus synthesis, Fitter, TimeQuest closure, `.sof` generation, or physical FPGA programming has been performed. The project is not yet board-programmable.
