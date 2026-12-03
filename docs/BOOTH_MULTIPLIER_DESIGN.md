# RV32M Radix-4 Booth Multiplier

## Purpose and architectural contract
This unit implements the multiply portion of RV32M for the 32-bit single-cycle core. It has no clock, start, busy, or done interface. The 64-bit product is combinational and the selected result is committed with the instruction at the core's normal rising edge.

The four RISC-V multiply operations use these operand interpretations:
- MUL: low 32 bits; low half is identical for signed and unsigned interpretations.
- MULH: signed rs1 × signed rs2; return product[63:32].
- MULHSU: signed rs1 × unsigned rs2; return product[63:32].
- MULHU: unsigned rs1 × unsigned rs2; return product[63:32].

## Implementation
File: `rtl/rv32m_booth_multiplier.sv`

1. Each operand is extended to 34 bits according to its signedness.
2. The multiplier is recoded using radix-4 modified Booth digits:
   - 000 and 111 → 0
   - 001 and 010 → +A
   - 011 → +2A
   - 100 → −2A
   - 101 and 110 → −A
3. Seventeen overlapping 3-bit groups are generated from the extended multiplier with an appended zero.
4. The 17 sign-extended partial products are shifted by 0, 2, 4, …, 32 positions.
5. A carry-save compressor tree reduces rows 17 → 12 → 8 → 6 → 4 → 3 → 2.
6. One final 64-bit carry-propagate addition produces the product.

### Why 17 Booth groups?
A 32-bit unsigned multiplier with bit 31 set must not be interpreted as a negative two's-complement number. The extra top group represents that high unsigned bit as a positive contribution at bit 32. For signed inputs the top extension bits are equal to the sign bit and the extra group recodes to zero. This top-group behavior is explicitly included in the directed test pool.

## Core integration
The core instantiates `rv32m_booth_multiplier`. The operand/control decode is kept separate from the main writeback decode to avoid a procedural sensitivity cycle. Divider/remainder operations remain separate and are not implemented by Booth.

## Verification
Testbench: `tb/tb_booth_multiplier.sv`

- 24 × 24 directed operand pairs covering zero, powers of two, Booth recoding patterns, sign boundaries, all-ones, and mixed bit patterns.
- 100,000 reproducible pseudo-random operand pairs.
- All four signedness combinations are checked for every pair.
- Total planned comparisons: 402,304 exact 64-bit comparisons.
- Reference uses independently sign-/zero-extended 64-bit operands and a behavioral multiplication expression in the testbench only.
- Core-level RV32M differential tests additionally check instruction decode, signedness selection, high/low result selection, and writeback integration.

CI toolchain:
- Icarus Verilog simulation.
- Verilator timed simulation and trace generation.
- GTKWave command-line VCD↔FST conversion checks; the VCD/FST files are downloadable artifacts and can be opened in GTKWave's GUI.
- Yosys hierarchy/process/structural check.
- Verilator strict lint.

## Generic synthesis comparison

A test-only behavioral operator baseline is kept in `tb/rv32m_mul_operator_reference.sv`; it is not instantiated by the CPU. CI now runs Yosys generic synthesis on both the Booth unit and this behavioral baseline and archives separate statistics. This is useful for a first logic-structure comparison, but generic cell counts are not FPGA LUT/DSP/ALM utilization and do not predict Quartus Fmax. Final selection must be based on the actual FPGA device and vendor timing reports.

## Design trade-off and unresolved timing question
This is a combinational radix-4 Booth tree chosen to preserve the project's single-cycle RV32M contract. It reduces the number of partial-product rows relative to a simple shift-add array, but it does not guarantee the best Fmax on every FPGA. The final adder, Booth selection, routing, and the separate divider may dominate the critical path. Area, Fmax, and power must be measured after selecting a concrete FPGA and running the vendor fitter/timing engine. If timing is inadequate, evaluate a separately versioned multi-cycle M-unit or a pipelined core; do not silently add wait cycles to this single-cycle baseline.

## References and source policy
- The project instruction matrix is authoritative for the required MUL/MULH/MULHSU/MULHU semantics and edge vectors.
- The project study guide requires combinational same-edge completion for the current single-cycle RV32M design.
- RISC-V ISA specification is normative for architectural results.
- Open-source CPU repositories are comparative engineering references, not code to copy blindly. Their ISA subsets, microarchitecture, licensing, and interfaces differ.
