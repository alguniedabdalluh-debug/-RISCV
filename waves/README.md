# Booth and RV32M core waveforms

The CI job emits two GTKWave traces:

- `build/booth_multiplier.vcd`: directed Booth corner-case sweep, including operand signedness, Booth recoding, all 17 partial products, and result.
- `build/rv32m_core.vcd`: actual RV32M instructions executing through the integrated core, including PC, operands, signedness controls, Booth product, writeback, and retirement count.

The Booth testbench disables VCD dumping before its 100,000-pair random regression to keep the interactive trace compact. The full random regression still executes and checks every result. The core-level trace covers the directed/random 80-pair RV32M instruction program.

## Run locally and open GTKWave

From the repository root:

```sh
mkdir -p build
iverilog -g2012 -s tb_booth_multiplier -o build/booth_sim rtl/rv32m_booth_multiplier.sv tb/tb_booth_multiplier.sv
vvp build/booth_sim
gtkwave build/booth_multiplier.vcd waves/booth_multiplier.gtkw

iverilog -g2012 -s tb_m_extension -o build/m_extension_sim rtl/rv32m_booth_multiplier.sv rtl/rv32im_zicsr_singlecycle_core.sv tb/tb_m_extension.sv
vvp build/m_extension_sim
gtkwave build/rv32m_core.vcd waves/rv32m_core.gtkw
```

CI also converts both VCD traces to FST and back to VCD using GTKWave's command-line utilities. A headless runner cannot display the desktop GTKWave GUI, but the uploaded VCD/FST files and save layouts are ready to open locally.
