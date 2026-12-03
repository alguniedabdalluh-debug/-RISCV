# Implementation status — 2026-12-03

## Architecture baseline
- 32-bit RV32 single-cycle SystemVerilog core.
- Selected profile: 53 instructions = 39 selected RV32I (FENCE excluded), 8 RV32M, 6 Zicsr.
- MRET is an additional machine-control instruction and is not counted in the 53.
- No FPGA board/device is selected; no Quartus device fit or TimeQuest timing closure is claimed.

## Booth multiplier hardening branch
- Branch: `feature/booth-radix4-multiplier`.
- New unit: `rtl/rv32m_booth_radix4.sv`.
- Integrated into MUL, MULH, MULHSU, MULHU in `rtl/rv32im_zicsr_singlecycle_core.sv`.
- Uses 17 radix-4 modified Booth groups, 66-bit signed intermediate accumulation, and independently selectable operand signedness.
- Remains fully combinational to preserve the single-cycle architecture. The divider is unchanged and remains a separate timing risk.
- Unit test: 256 directed operand pairs plus 100,000 seeded-random pairs, all four signedness combinations = 401,024 expected product comparisons.
- GTKWave trace: `build/booth_radix4.vcd`; save layout: `tb/booth_radix4.gtkw`.
- CI configured for Icarus simulation, Verilator simulation, GTKWave VCD/FST conversion, Verilator strict RTL lint, Yosys structural check and generic synthesis.

## Evidence still pending for this branch
- CI run for the Booth branch has not yet been confirmed.
- No formal proof or official RISC-V ACT run yet.
- No Quartus compilation/fitting/TimeQuest report or physical FPGA test.
- No evidence yet that the Booth critical path meets a target clock; selected device and SDC constraints are prerequisites.

## Reference policy
The user's Harris & Harris Chapter 7, Single-Cycle lecture/lab, architecture decision, instruction matrix, and project audit are used as design/verification references. Open-source Ibex, CORE-V, RISC-V ACT/Sail, Icarus, Verilator, GTKWave, and Yosys/nextpnr are studied as reference projects/tooling. Do not copy an external CPU wholesale; retain license/provenance and adapt only reviewed techniques.
