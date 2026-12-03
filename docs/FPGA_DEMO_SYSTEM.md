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
- Stores are suppressed while `reset_n` is low.
- Core reset resets the processor state but intentionally does not clear data RAM.
- Out-of-range instruction reads return a NOP; out-of-range data reads return zero and writes are ignored by the wrapper.

The current single-cycle core has no memory ready/valid or wait-state interface. The combinational read behavior must be preserved unless the core and its pipeline/control contract are redesigned. In particular, do not assume that the 64 KiB array will infer embedded block RAM: asynchronous read behavior may map to logic or MLAB resources. Resource use, Fmax, and timing are device- and Quartus-version-dependent and have not yet been measured.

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
10. A global simulation timeout.

## FPGA top-level I/O contract

| Direction | Port | Purpose |
|---|---|---|
| Input | `clk` | Board oscillator input; constrain only after confirming its frequency |
| Input | `reset_n` | Active-low core reset |
| Input | `ext_irq` | Optional active-high external interrupt request; synchronize/source policy must follow the core contract |
| Output | `led[7:0]` | Diagnostic status bits |
 
`pc_debug` and `retired_count_debug` are internal logic signals in the FPGA
top. The testbench reads them hierarchically, avoiding unnecessary external
pin assignments on boards with limited user I/O.

## Verification evidence and limits

On 2026-12-03, GitHub Actions run [#347](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47042353827), for commit `dc4dbd0fd7f13efd175f84b653ee65dd739093ec`, completed with all six jobs successful:

- Icarus simulation suite and retirement-reference checks.
- Verilator lint and Booth testbench.
- Yosys structural checks.
- Formal CSA sum-preservation invariant.
- FPGA demo Verilator simulation and Yosys structural check.
- Sail RISC-V 0.13.1 reference replay.

The FPGA demo simulation printed its PASS line. The Yosys wrapper check reported zero structural problems and no inferred latches. The Booth reference check covered 401,024 signedness comparisons (100,256 operand pairs × four signedness modes). Sail replay matched 45 smoke events, including all six Zicsr operations, and 70 extended RV32I events, including ALU, all six branches, jumps, byte-lane memory behavior, and directed accesses at the final word of the 64 KiB region. The smoke test explicitly writes MPP=Machine before comparing mstatus reads, aligning the restricted machine-mode DUT state with the Sail reference state for this sequence.

These results are not a claim of full ISA certification. The complete 53-instruction selected profile has not yet been run as one independent full-core architectural suite. The current Sail flow replays DUT-captured traces through Sail; it is not a direct DUT-side TestRIG DII socket implementation. No official RISC-V ACT certification, complete RVFI implementation, full-core formal proof, or complete CSR/trap/interrupt differential campaign is claimed.

## Quartus setup after board selection

1. Open `RISCV_FPGA_Demo.qpf`.
2. Select the exact FPGA part number under **Assignments > Device**.
3. Add pin assignments and I/O standards from the selected board's official manual.
4. Add a clock constraint using the confirmed oscillator frequency.
5. Run Analysis & Elaboration, Analysis & Synthesis, Fitter, and TimeQuest Timing Analyzer.
6. Review inferred memories, logic utilization, maximum clock frequency, slack, and warnings.
7. Generate the programming file only after the Fitter and timing results are acceptable.

No board/device, pinout, I/O voltage, or clock frequency is currently specified. Therefore the QSF intentionally omits device and pin assignments. No Quartus synthesis, Fitter, TimeQuest closure, `.sof` generation, or physical FPGA programming has been performed. The project is not yet board-programmable.
