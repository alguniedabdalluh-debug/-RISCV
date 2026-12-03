# RISC-V Graduation Project

## Approved design target
- 32-bit RISC-V core.
- Selected profile: 53 instructions (39 selected RV32I with FENCE excluded, 8 RV32M, 6 Zicsr).
- MRET is implemented as an additional machine-control instruction and is not counted in the 53.
- SystemVerilog RTL; Intel Quartus is the intended FPGA toolchain.
- FPGA board/device remains unselected.

## Current implementation
- Single-cycle RV32 core in `rtl/rv32im_zicsr_singlecycle_core.sv`.
- Dedicated radix-4 modified Booth multiplier in `rtl/rv32m_booth_multiplier.sv`.
- Self-checking directed and randomized testbenches.
- GTKWave VCD traces for the Booth unit and integrated RV32M core, with checked-in `.gtkw` layouts.
- Test-only behavioral multiplier baseline for Yosys generic synthesis comparison.

Booth work is tracked in [draft PR #2](https://github.com/alguniedabdalluh-debug/-RISCV/pull/2). Do not treat this RTL as a finished or fully compliant processor yet.

## Verification snapshot
- First Booth run: [GitHub Actions #59](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47014908546). Icarus Booth regression, Verilator timed Booth simulation, and Yosys structural check passed; strict lint and GTKWave conversion exposed issues that were corrected.
- Corrected workflow [#104](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47015987202) is pending. It includes strict lint, both core/unit waveforms, GTKWave conversion, and Yosys generic synthesis comparison.
- Booth regression target: 402,304 exact 64-bit comparisons over all four signedness combinations, including directed edge values and 100,000 seeded-random operand pairs. Explicit coverage checks all eight Booth recoding codes.

See `docs/BOOTH_MULTIPLIER_DESIGN.md`, `docs/OPEN_SOURCE_REFERENCES_AND_TOOLCHAIN.md`, and `docs/IMPLEMENTATION_STATUS.md`.

## Repository map
- `docs/`: architecture decisions, study guide, audit, instruction matrix, verification plan/results, Booth design, and toolchain references.
- `rtl/`: synthesizable SystemVerilog core and Booth multiplier.
- `tb/`: self-checking directed and differential testbenches plus synthesis-only reference model.
- `waves/`: GTKWave save files and instructions for viewing traces.
- `.github/workflows/`: automated simulation, lint, waveform, structural, and generic synthesis checks.

## Important limitations
- FENCE is excluded from this selected 53-instruction profile; this is not the complete unmodified RV32IM ISA.
- No official RISC-V architectural-suite pass or formal proof has been established.
- No Quartus synthesis, timing closure, board programming, or hardware bring-up has been performed.
- Booth multiplier and divider timing must be measured on the final FPGA device.
