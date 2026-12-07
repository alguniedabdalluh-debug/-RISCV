# RISC-V Graduation Project

## Approved design target

- 32-bit single-cycle RISC-V processor in SystemVerilog.
- Selected profile: exactly 53 instructions = 39 selected RV32I (FENCE excluded), eight RV32M, and six Zicsr operations.
- MRET is an additional machine-control instruction and is not counted in the 53.
- Intel Quartus is the intended FPGA toolchain.
- FPGA board/device remain unselected.

## Current RTL and FPGA demo

- `rtl/rv32im_zicsr_singlecycle_core.sv`: selected RV32I, RV32M, Zicsr, machine traps/interrupts, and MRET.
- `rtl/rv32m_booth_radix4.sv`: combinational radix-4 Booth multiplier for MUL/MULH/MULHSU/MULHU.
- `rtl/rv32_fpga_demo_top.sv`: compact 64 × 32-bit instruction ROM and 64 × 32-bit data RAM. Both reads remain combinational; Quartus attributes target regular logic cells.
- `firmware/demo.hex`: 18 retiring instructions and a self-loop; tests word 16, final word 63, and byte/halfword lanes.
- `tb/tb_fpga_demo_top.sv`: compact-memory integration test.
- `RISCV_FPGA_Demo.qpf/.qsf`: board-neutral Quartus starter with no guessed device/pins/clock.

The compact physical demo has 256 bytes of data RAM. The simulation-only DII endpoint and extended tests retain their independent 64-KiB memory model. See [ADR-003](docs/ADR-003_COMPACT_ASYNC_LOGIC_MEMORIES.md) and [ADR-002](docs/ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md). This reduces the memory footprint but does not prove that the full core fits any target FPGA.

## Parent verification baseline

PR #12 exact head `566f20b06774b57029aed9800c7d31728dc83adb` passed all seven GitHub Actions jobs in [run #47870349539](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47870349539). This is the parent baseline before the compact-memory changes. The new branch must pass a new exact-head CI run before the compact-memory update is marked verified.

## Normative ISA baseline

The active reference is RISC-V Ratified Specifications Library v20260120 (RV32I 2.1, M 2.0, Zicsr 2.0, Machine ISA 1.13). The instruction matrix is the source of truth.

## FPGA release gates

After selecting an exact board/device within the USD 140 total budget including shipping to Yemen: run Quartus Analysis & Elaboration, Analysis & Synthesis, Fitter, and TimeQuest; verify memory implementation and utilization; assign board-derived pins, I/O standards, and clock constraints; generate `.sof`; program and physically test. None of the device-specific stages is claimed complete.

## Important limits

- FENCE is excluded; this is not full RV32I/RV32IM compliance.
- No full-core formal proof, complete Booth equivalence proof, official RISC-V ACT certification, or upstream TestRIG vengine result is claimed.
- The multiplier and divider are combinational and may dominate timing.
- No Quartus fit, Fmax, .sof, or physical board test has been completed.
