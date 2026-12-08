# Open-source reference and toolchain study — 2026-12-03

This document records external projects and the user's Library materials reviewed while hardening the 32-bit single-cycle RV32IM/Zicsr project. External projects are reference material; their RTL is not copied into this project unless separately reviewed, licensed, adapted, and tested.

## Project-library references reviewed
- `MASTER_STUDY_AND_DESIGN_GUIDE_AR.md`: approved single-cycle contract, instruction semantics, M-extension edge cases, verification gates.
- `ADR-001_SINGLE_CYCLE_53_PLATFORM_INDEPENDENT_AR.md`: Single-Cycle decision; updated 8 Dec 2026 to 54 entries with FENCE included, MRET outside the count.
- `PROJECT_DEEP_AUDIT_AR.md`: Harris single-cycle example is educational and incomplete for M/Zicsr/traps; archived student core is multi-cycle and is not the current target.
- `docs/INSTRUCTION_MATRIX_54.csv` and `docs/VALIDATION_TEST_MATRIX.csv`: current instruction coverage and edge-case criteria.
- Harris & Harris Chapter 7, Lecture 08 Single-Cycle, and Lab 13 Single-Cycle are architectural/teaching references, not normative ISA specifications.
- Archived signed/unsigned multiplier examples are educational examples. They do not replace the signedness requirements for MUL/MULH/MULHSU/MULHU and were not copied into the Booth implementation.

RISC-V Unprivileged and Privileged specifications remain normative sources for instruction and CSR/trap semantics.

## Open-source RISC-V RTL and verification projects reviewed
1. **lowRISC Ibex** — https://github.com/lowRISC/ibex  
   Mature 32-bit SystemVerilog RISC-V core with extensive verification infrastructure and multiple multiplier architecture configurations. Direct RTL review of `rtl/ibex_multdiv_fast.sv` and `rtl/ibex_multdiv_slow.sv` shows that Ibex offers different multiplier/divider microarchitectures; its fast path uses three 17×17 partial multipliers for a one-cycle low product while the high product sequencing and divider control remain configuration/state dependent. This is an excellent area/performance reference, but not a direct match for this project's requirement that all selected RV32M operations complete in the same single-cycle contract. Not a drop-in replacement: its microarchitecture, feature set, pipeline, and integration differ from this single-cycle project.
2. **OpenHW CORE-V CV32E40P** — https://github.com/openhwfoundation/cv32e40p  
   A verified four-stage RV32 core. Its verification environment is maintained separately in **core-v-verif**: https://github.com/openhwfoundation/core-v-verif. Direct review of `rtl/cv32e40p_mult.sv` shows a subword/MAC-oriented multiplier with multi-cycle high-product control. Its published verification history demonstrates the value of combining simulation, inspection, and formal verification. We use its verification methodology as a benchmark, not its pipeline RTL.
3. **RISC-V Architectural Certification Tests** — https://github.com/riscv/riscv-arch-test  
   ACTs are certification tests, not a complete verification suite. They require DUT-specific configuration, linker map, and execution harness, and use the RISC-V Sail reference model. Adapt only tests relevant to this selected instruction profile and document unsupported extension boundaries such as FENCE.I and the restricted Machine environment.
4. **RISC-V Sail model** — https://github.com/riscv/sail-riscv  
   Formal executable ISA specification; suitable as an independent architectural reference once the test harness, memory map, and supported configuration are aligned.

## Open-source simulation and waveform tools
- **Icarus Verilog**: event-driven Verilog/SystemVerilog simulation used in CI.
- **Verilator**: independent simulator and strict lint engine; Booth unit is compiled and simulated separately from Icarus.
- **GTKWave**: waveform viewer, not a simulator. The testbench writes VCD traces and CI converts VCD to FST and back using GTKWave utilities. A GTKWave save file selects the relevant Booth internal signals.
- **Yosys**: structural checking and generic synthesis/statistics. It does not replace Intel Quartus device fitting or TimeQuest timing analysis.
- **SymbiYosys**: candidate formal-verification flow for properties that can be expressed and proven against a supported RTL subset. Formal proofs will be added only with meaningful assumptions and assertions.

## Intel Quartus and open-source alternatives
There is no open-source reimplementation of Intel Quartus Prime. A GitHub Docker project, **raetro/sdk-docker-fpga**, packages official Intel Quartus Lite installation files in containers: https://github.com/raetro/sdk-docker-fpga. It is a containerized distribution of Intel's proprietary tool, not an open-source Quartus clone. Its listed tags include older Quartus Lite releases and device families; compatibility must be checked against the eventual FPGA part.
The fully open-source **Yosys + nextpnr** flow supports several FPGA families. nextpnr lists Cyclone V through an experimental Mistral backend; this is not a general replacement for Quartus on Intel Cyclone IV/10 LP/MAX 10 devices, nor does it establish support for an unselected board.

## Booth implementation decision
- Dedicated combinational radix-4 modified Booth unit integrated for all four multiplication variants.
- 17 overlapping recoding groups are used so unsigned multiplier MSB handling is correct.
- Operand signedness is independent; required for MULHSU.
- 66-bit signed intermediate accumulation preserves the shifted partial-product range; the architecturally observed product is 64 bits.
- Single-cycle interface retained. No iterative multi-cycle start/busy/done interface is introduced.
- A balanced carry-save compressor tree is a possible later optimization. It must be compared using measured Yosys/Quartus area and timing, not assumed to be superior.

## Current validation boundary
The Booth testbench contains 256 directed operand pairs and 100,000 seeded-random pairs. Four signedness combinations are checked for each pair, totaling 401,024 comparisons. This includes an independent software-model cross-check performed during development; CI must still pass in both Icarus and Verilator before the RTL is accepted.
A passing unit test does not establish maximum frequency, placement, routing, or final FPGA timing. Those require a selected device and vendor timing constraints.
