# Booth multiplier waveforms

The CI job emits a compact VCD trace of the directed Booth corner-case sweep and a GTKWave save file.

After running the Booth testbench from the repository root:
```sh
mkdir -p build
iverilog -g2012 -s tb_booth_multiplier -o build/booth_sim rtl/rv32m_booth_multiplier.sv tb/tb_booth_multiplier.sv
vvp build/booth_sim
gtkwave build/booth_multiplier.vcd waves/booth_multiplier.gtkw
```

The full 100,000-pair pseudo-random differential regression continues after `$dumpoff`, so it does not inflate the interactive waveform. The random test still executes all four signedness combinations and checks every 64-bit product. CI also converts the VCD to FST and back to VCD using GTKWave utilities.
