# RISC-V Graduation Project

## Approved design target
- 32-bit RISC-V core.
- Selected profile: 53 instructions (39 selected RV32I with FENCE excluded, 8 RV32M, 6 Zicsr).
- MRET is implemented as an additional machine-control instruction and is not counted in the 53.
- SystemVerilog RTL; Intel Quartus is the intended FPGA toolchain.
- FPGA board/device remains unselected.

## Current implementation
The repository contains a single-cycle RTL implementation, self-checking testbenches, and a GitHub Actions workflow. The current feature branch integrates a dedicated radix-4 Booth multiplier for all RV32M multiply variants. The active hardening work is on `hardening/rv32im-zicsr-v1` and is tracked in draft PR #1. Do not treat the RTL as a finished or fully compliant processor yet.

## Verification snapshot
Latest passing run: [GitHub Actions #49](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47013649175).
- 640 RV32M differential results.
- 800 RV32I register-ALU differential results.
- Directed RV32I, CSR, trap, MRET, and interrupt tests.
- Strict Verilator lint passed without RTL warnings; Yosys structural check found zero problems and no inferred latches.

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
