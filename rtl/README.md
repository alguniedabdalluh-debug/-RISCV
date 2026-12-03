# RTL

The active implementation target is the platform-independent RV32IM + Zicsr single-cycle core. Do not copy the legacy multi-cycle student FSM into this directory as the target implementation. Keep experimental or legacy designs under a clearly named archive path.

## Production RTL compile order
1. `rv32m_booth_radix4.sv` — combinational radix-4 Booth multiplier used by MUL/MULH/MULHSU/MULHU.
2. `rv32im_zicsr_singlecycle_core.sv` — top-level core.

Example:
```sh
iverilog -g2012 -s tb_top -o build/simv \
  rtl/rv32m_booth_radix4.sv \
  rtl/rv32im_zicsr_singlecycle_core.sv \
  tb/tb_top.sv
```

Memory read ports are combinational by contract. Stores commit on the rising edge. See `docs/ARCHITECTURE_AND_INTERFACE.md`.

The Booth unit is fully combinational to preserve the single-cycle instruction contract. It uses 17 radix-4 recoding groups, a six-level carry-save compressor tree, and one final adder. Device-specific timing has not been established because the FPGA target is not selected.
