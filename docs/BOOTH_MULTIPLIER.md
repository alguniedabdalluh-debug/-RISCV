# Radix-4 Booth multiplier design note

## Integration
The RV32M multiplication datapath uses `rv32m_booth_radix4`, a fully combinational radix-4 modified Booth multiplier. It replaces inferred `*` operators for MUL, MULH, MULHSU, and MULHU. The divider remains a separate combinational implementation and is not changed by this commit.

## Algorithm
- Recode the multiplier into 17 overlapping radix-4 groups.
- Use the implicit low bit q[-1] = 0.
- Extend the multiplier by two bits: sign extension for signed B, zero extension for unsigned B. The 17th group is required to handle an unsigned operand with bit 31 set correctly.
- Each group selects 0, +A, +2A, -A, or -2A.
- Accumulate the shifted partial products in a signed 68-bit intermediate and return the low 64 bits.
- Operand A and B signedness are independently selectable, covering signed×signed, signed×unsigned, unsigned×signed, and unsigned×unsigned. RV32M uses the first, second, and fourth forms.

## Timing and area tradeoff
This implementation is combinational and preserves the single-cycle interface contract; it does not add start/busy/done or extra clock cycles. The 17-group accumulation can still be a long critical path. A future optimization may use a balanced carry-save compressor tree and one final carry-propagate adder, but it must be compared by synthesis and timing evidence before replacement.

## Verification
`tb/tb_booth_multiplier.sv` checks all four signedness combinations against independent 64-bit reference products for 256 directed operand pairs and 100,000 seeded-random pairs (100,256 pairs × 4 = 401,024 mode checks). The core-level RV32M regression remains enabled to verify integration into MUL/MULH/MULHSU/MULHU.

The testbench writes `build/booth_radix4.vcd`; `tb/booth_radix4.gtkw` saves the key internal signals for GTKWave. The VCD is a post-simulation waveform; GTKWave is a viewer, not a simulator.
