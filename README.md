# RISC-V Graduation Project

## Approved design target
- 32-bit RISC-V core.
- Selected profile: 53 instructions (39 selected RV32I with FENCE excluded, 8 RV32M, 6 Zicsr).
- MRET is implemented as an additional machine-control instruction and is not counted in the 53.
- SystemVerilog RTL; Intel Quartus is the intended FPGA toolchain.
- FPGA board/device remains unselected.

## Current implementation
The repository contains a single-cycle RTL implementation, self-checking testbenches, and a GitHub Actions workflow. The current feature branch integrates a dedicated radix-4 Booth multiplier for all RV32M multiply variants and is tracked in draft [PR #3](https://github.com/alguniedabdalluh-debug/-RISCV/pull/3). The RTL is not yet a finished or fully compliant processor.

## Verification snapshot
Latest passing integrated-branch run: [GitHub Actions #366](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47044244522), commit `67f2cb0f0cbaa2f615ee2c0001b3a5a1afe0c653` (all six jobs passed, including Sail comparison of 45 smoke events and 70 extended RV32I events across the 64 KiB test memory window).
- Icarus and Verilator Booth RTL tests: 401,024 signedness checks each.
- Core-level RV32M integration: 1,600 differential results; RV32I ALU: 800 results.
- Trap/CSR/MRET/interrupt, extended RV32I, and waveform VCD/FST conversion checks passed.
- Strict Verilator lint passed without RTL warnings; Yosys structural check found zero problems and no inferred latches.
- Formal verification, official RISC-V ACT, Quartus device timing, and physical FPGA testing remain open.

See `docs/VERIFICATION_RESULTS.md`, `docs/IMPLEMENTATION_STATUS.md`, `docs/BOOTH_MULTIPLIER.md`, and `docs/OPEN_SOURCE_REFERENCE_STUDY.md` for evidence and remaining gates.

## Repository map
- `docs/`: architecture decisions, design guide, audit, instruction matrix, verification plan and results.
- `rtl/`: synthesizable SystemVerilog core.
- `tb/`: self-checking directed and differential testbenches.
- `.github/workflows/`: automated simulation and lint.

## Important limitations
- FENCE is excluded from this selected 53-instruction profile; this is not the complete unmodified RV32IM ISA.
- No formal verification or official architectural-suite pass has been established.
- No Quartus synthesis, timing closure, board programming, or hardware bring-up has been performed.
- Combinational multiply/divide timing must be measured on the final FPGA device.


## FPGA demo system (`feature/fpga-demo-system`)
A platform-neutral FPGA top-level has been added and its latest complete CI run passed:
- `rtl/rv32_fpga_demo_top.sv` integrates the core with a 256-word instruction ROM and a 64 KiB data RAM.
- Default reset/memory base is `0x80000000`; the core reset vector is now a parameter and remains `0x00000000` by default for existing tests.
- `firmware/demo.hex` executes 18 retired RV32I instructions covering arithmetic, word and byte-lane stores/loads, the final RAM word, and a self-loop.
- `tb/tb_fpga_demo_top.sv` checks x0, register results, RAM word 0/16/last-word behavior, byte strobes, reset vector, retirement reset, and RAM retention.
- The complete CI run also passed the existing Icarus/Verilator/Booth, Yosys, CSA formal, and Sail trace-replay jobs.
- `RISCV_FPGA_Demo.qpf/.qsf` are starter Quartus project files.

The latest GitHub Actions run #347 passed all six jobs, including the FPGA demo simulation. This is not evidence of Quartus fitting or physical FPGA operation. No device, pinout, I/O standard, or clock frequency is assigned because the board has not been selected. The combinational-read memory interface may use logic/MLAB resources; block-RAM mapping and timing are unverified.
