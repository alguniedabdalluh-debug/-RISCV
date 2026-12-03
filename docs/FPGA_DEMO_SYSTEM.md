# FPGA demo system

## Included system
- `rtl/rv32_fpga_demo_top.sv`: platform-neutral FPGA top level.
- `rtl/rv32im_zicsr_singlecycle_core.sv`: single-cycle RV32 core, with configurable `RESET_PC` parameter (default remains zero for existing testbenches).
- `rtl/rv32m_booth_radix4.sv`: shared radix-4 Booth multiply datapath.
- `firmware/demo.hex`: demonstration program.
- `tb/tb_fpga_demo_top.sv`: self-checking system-level simulation.
- `RISCV_FPGA_Demo.qpf/.qsf`: Quartus Prime project files.

## Address map
The demo top defaults to `RESET_PC = 0x80000000`.
- Instruction ROM: `0x80000000 .. 0x800003FF` (256 x 32-bit words).
- Data RAM: `0x80000000 .. 0x8000FFFF` (64 KiB, 16K x 32-bit words).
- The two memories are separate Harvard memories and intentionally share the same base address.

## Memory timing contract
The existing core is single-cycle and requires combinational instruction and data reads. The demo top honors that contract. The 64 KiB data array may map to FPGA logic or MLAB resources rather than embedded block RAM, depending on the target device and Quartus inference. Resource use, Fmax, and timing must be measured after selecting the actual FPGA part. Do not claim block-RAM inference or timing closure from RTL simulation.

## Demo firmware
The program performs:
1. LUI to establish the 0x80000000 memory base.
2. Two ADDI instructions.
3. ADD.
4. SW to data address 0x80000040.
5. LW from the same address.
6. ADDI to verify the loaded value.
7. JAL self-loop.

The testbench checks register results, the stored word, load-back, PC reset vector, GPR reset, and data-memory retention across core reset.

## Open in Quartus
1. Open `RISCV_FPGA_Demo.qpf`.
2. In **Assignments > Device**, select the exact part number on the purchased FPGA board.
3. Add the board-specific pin assignments and I/O standards from the board manual.
4. Add a clock constraint only after confirming the board oscillator frequency.
5. Run **Analysis & Elaboration**, then **Analysis & Synthesis**, **Fitter**, and **TimeQuest Timing Analyzer**.

No board, FPGA part, pinout, I/O voltage, or oscillator frequency is currently specified. Therefore this project intentionally contains no device or pin assignments and is not yet a board-programmable .sof image. The current core also has no bus wait-state interface; its combinational-read memory contract must be preserved unless the core is redesigned for synchronous block RAM.
