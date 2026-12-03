# Open-source reference projects and verification toolchain

## Reference projects reviewed

These repositories are engineering references, not code to copy wholesale. Their pipelines, privilege support, interfaces, licensing, and supported ISA profiles differ from this single-cycle 53-instruction project.

| Project | What to study | Important difference / caution |
|---|---|---|
| [lowRISC Ibex](https://github.com/lowRISC/ibex) | SystemVerilog structure, configurable multiplier architecture, verification discipline, integration boundaries | Production-oriented configurable core; not the same microarchitecture or exact project ISA profile |
| [YosysHQ PicoRV32](https://github.com/YosysHQ/picorv32) | M-extension unit separation, PCPI multiply/divide boundary, self-checking tests | Repository was archived in September 2026; configurable RV32IMC core with different interfaces |
| [OpenHW CV32E40P](https://github.com/openhwfoundation/cv32e40p) | Pipeline organization, LSU/bus interface, verification/documentation structure | Four-stage pipeline and additional extensions; not a single-cycle template |
| [RISC-V Architectural Tests](https://github.com/riscv/riscv-arch-test) | Official ACT4 framework and configuration-driven self-checking ELFs | These are certification tests, not a complete verification suite; generated ELFs must still be run on the DUT |
| [RISC-V Sail model](https://github.com/riscv/sail-riscv) | Independent architectural reference results for supported ISA configuration | Must be configured to match this project's selected ISA and machine-mode subset |
| [YosysHQ riscv-formal](https://github.com/YosysHQ/riscv-formal) | Formal ISA properties and RVFI-based retirement checking | Requires an RVFI wrapper/interface; current core does not yet expose RVFI, so no formal pass is claimed |

## Open-source RTL simulation and waveform flow

1. **Icarus Verilog** compiles and runs the directed and differential SystemVerilog testbenches.
2. **Verilator** runs an independent timed simulation for the Booth unit and performs strict RTL lint.
3. **GTKWave** opens VCD/FST traces. The CI job emits a VCD, converts it to FST with `vcd2fst`, and converts it back with `fst2vcd` to validate trace readability. The desktop GUI itself is not displayed by a headless GitHub runner.
4. **Yosys** elaborates and checks the synthesizable hierarchy, processes, and structural connectivity.
5. **SymbiYosys + riscv-formal** is the planned formal-verification phase after adding an RVFI-compatible retirement wrapper.
6. **Cocotb** is a possible next testbench layer for Python-generated randomized sequences and scoreboards; it is not yet part of the passing CI.

GHDL is an open-source VHDL simulator, but this repository's active implementation is SystemVerilog; using GHDL alone would not simulate the current RTL.

## FPGA synthesis and place-and-route: Quartus question

There is no complete open-source clone of Intel Quartus. The open-source Yosys + nextpnr ecosystem can synthesize and implement designs for supported FPGA families, but device support is architecture-specific.

- Mature open flows exist for Lattice iCE40 and ECP5, plus several other families.
- nextpnr lists Cyclone V through the Mistral backend as **experimental**. It is not a drop-in, fully validated replacement for Quartus.
- For an Intel FPGA board, the final authoritative vendor flow remains Intel Quartus (Analysis & Synthesis, Fitter, and TimeQuest). The exact device must be selected before this can be run.
- The current project has no selected FPGA device, QSF pin map, or SDC timing constraints. Therefore no Quartus fit, timing, resource, or hardware result is claimed.

## CI interpretation

A passing compile, simulation, lint, or Yosys check only validates the exact source and test scope executed by that job. It does not by itself establish full ISA compliance, formal correctness, timing closure, or physical FPGA operation. Every warning must be classified and every failure investigated; no warning is suppressed merely to make the build green.
