# Radix-4 Booth multiplier design note

## Integration
The RV32M multiplication datapath uses `rv32m_booth_radix4`, a fully combinational radix-4 modified Booth multiplier. It replaces inferred `*` operators for MUL, MULH, MULHSU, and MULHU. The divider remains a separate combinational implementation and is not changed by this commit.

## Algorithm
- Recode the multiplier into 17 overlapping radix-4 groups.
- Use the implicit low bit q[-1] = 0.
- Extend the multiplier by two bits: sign extension for signed B, zero extension for unsigned B. The 17th group is required to handle an unsigned operand with bit 31 set correctly.
- Each group selects 0, +A, +2A, -A, or -2A.
- Compress the 17 shifted partial products through a balanced six-level 3:2 carry-save tree, then use one final carry-propagate adder. The intermediate rows are 68 bits wide; return the low 64 bits.
- Operand A and B signedness are independently selectable, covering signed×signed, signed×unsigned, unsigned×signed, and unsigned×unsigned. RV32M uses the first, second, and fourth forms.

## Timing and area tradeoff
This implementation is combinational and preserves the single-cycle interface contract; it does not add start/busy/done or extra clock cycles. The balanced carry-save tree reduces the serial adder chain to six compressor levels plus one final carry-propagate adder. Actual critical-path delay and area still require synthesis and device-specific timing; no frequency improvement is claimed before measurement.

## Verification
`tb/tb_booth_multiplier.sv` checks all four signedness combinations against independent 64-bit reference products for 256 directed operand pairs and 100,000 seeded-random pairs (100,256 pairs × 4 = 401,024 mode checks). The core-level RV32M regression remains enabled to verify integration into MUL/MULH/MULHSU/MULHU.

The testbench writes `build/booth_radix4.vcd`; `tb/booth_radix4.gtkw` saves the key internal signals for GTKWave. The VCD is a post-simulation waveform; GTKWave is a viewer, not a simulator.
