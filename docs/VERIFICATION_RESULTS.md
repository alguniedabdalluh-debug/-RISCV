# Historical verification results — snapshot through 4 December 2026

> **Historical archive — not the current project status.** This file preserves older CI evidence and remains historical. Current controlling status is 54 instruction entries (40 RV32I including FENCE + 8 RV32M + 6 Zicsr), CPU/I²C sensor-BFM/IRQ/MRET integration PASS, standalone UART PASS, and CPU UART polling TX/RX PASS (0xA5/0x3C; IRQ_EN=0). Exact PR #17 head `15e3f5ac80d77656c32b2e558b37bb8effb00e1c` passed CI #728 7/7. UART ISR, PC-host protocol, GCC bare-metal C, physical FPGA/sensor and official ACT remain open/unclaimed. See [current implementation status](IMPLEMENTATION_STATUS.md), [ISA baseline](ISA_BASELINE.md), and [handoff](PROJECT_HANDOFF_2026-12-08.md).

# Previous verification results — 4 December 2026

## Latest verified branch head
- Commit `494b5bf241e9e5dc1e4039a127f4280f9bdc33e0` passed GitHub Actions run [#477](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47215443512): all seven jobs completed successfully (Icarus, Verilator lint, Yosys structural/synthesis, Booth CSA formal invariant, FPGA demo system, direct DII/Sail tandem, and Sail RVFI-DII reference).
- This run includes the new architectural memory access-fault inputs, FPGA/DII integration, and the five-case access-fault regression.
- Run [#476](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47214027072) on `86dbeb49753eb12db4b0bb5989038904e950ce61` also passed all seven jobs after adding asynchronous reset assertion and two-clock synchronized release in the FPGA demo.
- Run [#475](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47211517045) passed all seven jobs on `28ec29039d45a4f7693596c1674c01c87ccc7aee`, including the Zicsr write-intent, mandatory machine CSR/mconfigptr, MIP write permissions, and machine counter regressions.
- These results establish bounded test success for the exact tested commits; they are not proof that all possible defects or state combinations have been eliminated.

## Design baseline
- 32-bit RV32 single-cycle SystemVerilog core.
- Selected and final project profile: exactly 53 instructions = 39 selected RV32I (FENCE excluded), 8 RV32M, and 6 Zicsr. MRET is an additional machine-control instruction outside the 53-instruction count. The 53-instruction profile is the intended final target, not a partial 60-instruction target.
- MRET is an additional machine-control instruction and is not counted in the 53.
- Board/device remains unselected; no Quartus device fit, TimeQuest timing closure, or physical FPGA test is claimed.

## Historical hardening baseline
- GitHub Actions run [47013649175](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47013649175) passed the pre-Booth hardening baseline.
- That run covered directed RV32I, CSR, trap, MRET, interrupt, 640 RV32M differential results, 800 RV32I register-ALU differential results, strict Verilator lint, and Yosys structural checking.
- This historical run does not validate the later Booth feature branch.

## Booth feature branch — verified CI
- Branch: `feature/booth-radix4-multiplier`.
- Commit: `4f5b84bbaa02e23fc44ace5588c2b59a615eafbc`.
- Latest GitHub Actions run [47023467332](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47023467332): all four jobs completed successfully, including the new Z3-based formal invariant job.
- Icarus Verilog:
  - Core directed smoke test passed; retired=43.
  - RV32M core-level differential test passed: 1,600 results across 200 operand pairs.
  - RV32I register-ALU differential test passed: 800 results across 80 operand pairs.
  - Trap/CSR test passed for synchronous traps, misalignment, read-only CSR protection across CSRRW/CSRRS/CSRRC/CSRRWI/CSRRSI/CSRRCI, MRET, vectored interrupt, unsupported CSR, illegal shift encodings, illegal load/store funct3, and excluded FENCE.
  - New `tb_zicsr_ops.sv` passed all six Zicsr operations, zero-source write suppression, `rd=x0` write semantics, and read-only `mcycle` access.
  - Extended RV32I ALU, load/store lanes, branches, JAL/JALR, and U-type tests passed.
  - Dedicated Booth RTL stress test passed: 401,024 signedness checks over 100,256 operand pairs.
- Independent Python Booth reference passed 401,024 comparisons over the same deterministic operand-pair sequence.
- Verilator 5.032:
  - Strict core RTL lint (`--lint-only --timing -Wall`) passed without RTL warnings.
  - Booth testbench compiled and ran; 401,024 signedness checks passed.
- GTKWave tooling:
  - GTKWave, `vcd2fst`, and `fst2vcd` were present.
  - VCD was generated, converted to FST, converted back to VCD, and the returned VCD passed signal-name checks for `product` and `booth_code`.
  - Simulation and synthesis artifacts were uploaded by CI. This verifies waveform generation/conversion, not a manual visual inspection of the GTKWave GUI.
- Yosys:
  - Hierarchy, process lowering, optimization, structural check, and generic synthesis completed.
  - `check -assert` reported 0 structural problems; no latches were inferred.
  - Generic synthesis is a technology-independent estimate, not FPGA resource/timing closure.
  - Yosys reports that the Booth intermediate arrays and register-file array are mapped to lists of registers. These are expected consequences of the current combinational arrays/register-file coding and must be considered in later device-specific resource analysis.
  - Generic mapped statistics in this run: 9,842 cells for the standalone Booth module and 40,939 cells in the synthesized core hierarchy. These are Yosys generic logic cells, not Intel FPGA ALMs/LABs.

## Limited formal result — passed
- `formal/booth_csa_formal.sv` instantiates the actual `rv32m_booth_radix4` RTL with arbitrary 32-bit operands and both signedness controls.
- Yosys 0.52 generated the SMT model and Z3 proved that the sum of the 17 generated partial products equals the sum of the two final CSA rows modulo 2^68. CI job `formal-csa-invariant` passed in run [47023467332](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47023467332).
- This is a proof of the CSA reduction-tree sum-preservation invariant only. It does not prove the Booth recoding table, full product equivalence, any RV32M instruction, or the full core.

## Verification limits — still open
- No full-multiplier equivalence proof, full-core formal proof, or official RISC-V Architectural Certification Tests (ACT) run.
- The directed/random tests are substantial but not exhaustive over every instruction encoding, state combination, CSR interaction, or exception sequence.
- A bounded Sail 0.13.1 RVFI-DII differential check passed for the first 23 sequential RV32I/M arithmetic instructions (including all eight RV32M operations), plus a taken BEQ, its target instruction, LUI, and AUIPC in CI run [47029298885](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47029298885). Seven intervening DUT memory events were replaced by NOP fillers; no memory comparison is claimed. This is not a complete-core reference comparison.
- No Quartus Analysis & Synthesis, Fitter, TimeQuest timing report, device utilization, or maximum frequency is available because the FPGA part and board are not selected.
- No physical FPGA programming, board-level memory integration, reset/clock validation, or hardware bring-up has been performed.
- The combinational divider and multiplier may dominate the critical path; timing feasibility is unknown until the target device and constraints are defined.
- The asynchronous-read instruction/data memory contract may not infer embedded block RAM directly; memory implementation must be reviewed for the selected FPGA.

## Release policy
Do not merge or label the processor as fully compliant, error-free, or hardware-ready on the basis of these tests. Keep PR #8 as a draft until the remaining architectural, formal, platform, and hardware gates are reviewed.

## Independent retirement reference — smoke-program scope
- The retirement monitor now emits a monotonically increasing `event_seq` separately from `retired_count`, so trap events cannot duplicate event identifiers.
- At every sampled instruction boundary, the monitor checks that the previous event's predicted next PC equals the PC actually observed at the following boundary.
- CI runs `scripts/retirement_reference_check.py` against the 43-event `tb_top` mixed RV32IM/Zicsr trace. This separate Python interpreter decodes the captured instruction words, maintains its own GPR state, byte-addressed memory, and the exercised `mstatus`/`mscratch` state, and compares PC transitions, register results, memory lanes/strobes, and CSR effects.
- The checker includes four negative controls that corrupt the fetched instruction, a register result, next PC, and store byte-enable field; each mutation must be rejected.
- Scope is deliberately limited to this fixed 43-event smoke program. This is not Sail integration, not random-program differential testing, and not full-core architectural verification. Unsupported instructions fail closed.


## Independent Sail differential check — bounded first slice passed
- CI run [47028816766](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47028816766) passed all five jobs, including `sail-rvfi-dii-reference`.
- The job installs the pinned Sail RISC-V 0.13.1 Linux x86-64 release and verifies its reported version and RV32IM ISA string.
- `scripts/sail_rvfi_dii_check.py` replays the first 23 DUT trace events over Sail RVFI-DII v1 and compares each instruction word, trap flag, destination register address/value, and PC before/after. All 23 matched, including MUL, MULH, MULHSU, MULHU, DIV, DIVU, REM, and REMU.
- The initial run validated the arithmetic prefix; a later extension now also covers the taken BEQ smoke suffix and a separate 61-event extended RV32I trace with all six branch conditions, JAL, JALR, and U-type instructions. Memory instructions are NOP-substituted and not compared.
- Sail's DII v1 `rvfi_order` field is not used because the pinned Sail source zero-initializes the packet and does not populate that field in the current DII path.
- This is not a complete RVFI implementation on the DUT, not TestRIG/ACT4, and not full-core equivalence.


## Sail RVFI-DII smoke and control-flow slice — passed
- CI run [47029298885](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47029298885) passed all five jobs, including the pinned Sail reference job.
- Sail 0.13.1 executed 34 DII packets: 23 actual DUT arithmetic instructions, seven NOP fillers replacing the memory portion, and four actual DUT suffix instructions.
- All eight RV32M operations matched, as did the taken BEQ, branch target ADDI, LUI, and AUIPC. Instruction words, trap flags, destination addresses/values where applicable, and PC before/after matched.
- This remains bounded: memory, CSR, traps, interrupts, JAL/JALR, and random programs are not covered by this smoke-trace comparison. The extended RV32I/JAL/JALR testbench trace is being added as a separate follow-up gate.


## Sail RVFI-DII extended architectural comparison — passed
- CI run [47029684535](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47029684535) passed all five jobs, including the pinned Sail reference job.
- The `tb_top` replay processed 34 DII packets: 23 actual arithmetic instructions, seven NOP fillers replacing the memory section, and the taken BEQ plus its target ADDI, LUI, and AUIPC. All compared instruction/result/PC fields matched.
- The `tb_rv32i_extended` replay processed 61 executed events. Sail matched the non-memory ALU and control-flow instructions, including all six branch conditions, JAL, JALR, LUI, and AUIPC. Load/store instructions were replaced by NOPs to preserve PC progression; their memory effects and load results were not checked.
- PC-relative result normalization handles AUIPC/JAL/JALR and dependent ADDI/ADD values using tracked PC-origin taint. An earlier adapter attempt exposed a missing ADDI normalization; the adapter was corrected and the full Sail job then passed.
- No CSR/trap/interrupt Sail comparison, randomized Sail differential test, external TestRIG vengine, ACT certification, or full-core proof is claimed.


## Sail byte-lane memory comparison — passed
- CI run [47030494094](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47030494094) passed all five jobs.
- The extended trace executed 62 events. Sail and the DUT matched memory access byte addresses, byte masks, read/write data, and load destination values for SW, SB, SH, LB, LH, LBU, and LHU cases.
- DUT bus values are 32-bit aligned words with lane-shifted write data and strobes. The checker normalizes these to the byte-addressed RVFI-DII representation before comparing.
- The data-memory testbench is still a 1 KiB array, and the directed test covers three words at offsets 0x40, 0x44, and 0x48. This is not a full 64 KiB memory-map validation.


## External interrupt mask regression — passed
- CI run [#444](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47189101624), commit `8a53d0b0b78d02b9aa8725874b534baa75b01a02`, passed all seven jobs.
- New Icarus testbench `tb/tb_interrupt_mask.sv` passed. It verifies synchronized external IRQ behavior while global MIE is masked, real CSR enable, direct trap entry, `mepc`/`mcause`, MIE/MPIE/MPP stacking, level deassertion, MRET return, and absence of a spurious retrap.
- Existing 441-instruction direct DUT/Sail tandem, 138-instruction EndOfTrace reset probe, Booth stress, FPGA demo, Verilator lint, Yosys structural checks, and formal CSA invariant all passed again in the same run.
- This does not add asynchronous interrupt comparison to the direct Sail DII campaign; the new interrupt regression is a local self-checking RTL simulation. It is bounded evidence, not exhaustive privilege/interrupt verification.

## CSR write-intent corner-case regression — pending
- RTL correction changes CSRRS/CSRRC write-intent detection from source data value to the encoded source register index. This aligns the write-attempt decision with Zicsr semantics: a non-x0 source register with zero contents is still a write attempt; x0 and zero zimm suppress writes for set/clear forms.
- New Icarus testbench `tb/tb_zicsr_write_intent.sv` includes two positive suppression controls and seven negative read-only counter-alias cases covering `cycle`, `cycleh`, `instret`, and `instreth`, including CSRRS/CSRRC with `rs1=x3` while `x3=0` and CSRRSI/CSRRCI with nonzero zimm.
- The test checks illegal-instruction cause, `mepc`, `mtval`, trap-vector redirection, and suppression of destination-register/data-memory side effects.
- **Status: PASS in CI #475** on tested SHA `28ec29039d45a4f7693596c1674c01c87ccc7aee`.
## Mandatory machine identification CSR regression — pending
- The RTL now provides required reads for `misa`, `mvendorid`, `marchid`, `mimpid`, and `mhartid`. This core reports zero for these fields; `misa` is treated as a hardwired all-zero WARL view, so writes are ignored rather than trapped.
- `tb/tb_mandatory_machine_csrs.sv` checks that the five CSR reads are legal and return zero, that writing `misa` remains legal and does not change its value, and that a write attempt to read-only `mhartid` raises illegal-instruction with the expected `mepc`/`mtval`.
- **Status: PASS in CI #475** on tested SHA `28ec29039d45a4f7693596c1674c01c87ccc7aee`, including the `mconfigptr` read/write case.
## MIP field-level write permissions — pending
- The `mip` CSR no longer rejects every write attempt. The machine external-interrupt pending bit is read-only and reflects the synchronized platform input; writes to this read-only field view are accepted at the CSR level and have no effect. Unimplemented pending fields remain zero.
- New `tb/tb_mip_write_permissions.sv` checks CSRRW/CSRRS/CSRRC/CSRRSI/CSRRCI writes without illegal-instruction traps, then verifies that writing zero or one does not clear or synthesize the external MEIP level.
- **Status: PASS in CI #475** on tested SHA `28ec29039d45a4f7693596c1674c01c87ccc7aee`.
## Machine counter CSR regression — pending
- Writable machine counter CSRs are now implemented: `mcycle/mcycleh` at `0xB00/0xB80` and `minstret/minstreth` at `0xB02/0xB82`. Read-only shadows `cycle/cycleh/instret/instreth` remain at `0xC00/0xC80/0xC02/0xC82`.
- The sequential logic gives explicit counter writes priority over automatic updates for the addressed counter; an `minstret` write does not get overwritten by the same-cycle retirement increment.
- New `tb/tb_machine_counters.sv` programs low/high writes and reads through the shadow aliases and checks the architectural values and no-trap behavior.
- **Status: PASS in CI #475** on tested SHA `28ec29039d45a4f7693596c1674c01c87ccc7aee`.
## mconfigptr read-only CSR — pending
- Added required read-only `mconfigptr` (`0xF15`) support with a value of zero to indicate no published configuration data structure.
- The mandatory machine CSR regression now validates a legal zero read and an illegal write attempt with expected cause, `mepc`, `mtval`, and trap vector.
- **Status: PASS in CI #475** on tested SHA `28ec29039d45a4f7693596c1674c01c87ccc7aee`. This is based on the current RISC-V Ratified Privileged Architecture Machine ISA 1.13.


## Memory access-fault regression — passed
- The core now accepts `imem_access_fault` and `dmem_access_fault`. Instruction access faults report cause 1 and `mtval=PC`; load/store access faults report causes 5/7 and `mtval=effective address`.
- The FPGA wrapper asserts these signals for out-of-range ROM/RAM accesses. The simulation-only DII endpoint ties instruction-fetch fault low because instructions are injected directly and derives data faults from its 64 KiB aperture.
- `tb_memory_access_faults.sv` passed five scenarios: instruction fetch fault, load fault, store fault, misalignment-versus-access-fault priority, and illegal-load-versus-access-fault priority. It checks `mcause`, `mepc`, `mtval`, destination suppression, and store suppression.
- GitHub Actions run [#477](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47215443512), exact head `494b5bf241e9e5dc1e4039a127f4280f9bdc33e0`, passed all seven CI jobs.


## Compact FPGA memory update — exact-head CI #568

GitHub Actions [run #47876573865](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47876573865) completed **7/7 success** on exact SHA `3a97bb1f9a8ffc3bb017487dde41c930c82a4565` (branch `feature/compact-memory-validation`). Jobs: Icarus simulation, FPGA demo system, direct DUT/Sail DII tandem, Yosys structural check, Verilator lint, Booth CSA invariant, and Sail RVFI trace replay.

Verified on this exact head:
- 53-instruction architecture guard: 39 selected RV32I + 8 RV32M + 6 Zicsr; FENCE excluded and MRET outside the count.
- Full-core ALU: 190,000 checks; full-core RV32M: 100,000 checks.
- Decoder fuzz: 10,000 random 32-bit instruction words.
- Booth: 401,024 signedness checks.
- Direct DUT/Sail tandem: 26,238 matching instruction events plus 2,058 EndOfTrace/reset-probe events.
- FPGA compact demo: Icarus compile, Verilator build/run, and Yosys structural check passed. Firmware retired 18 instructions and checked word 16, final word 63 at `0x800000FC`, byte/halfword lanes, reset, and RAM retention.
- Library guard: 11 required files, 53 instruction rows, 85 validation rows, synchronized source/library CSVs, and all README internal links resolve.

This is simulation/lint/generic-structure evidence. It is **not** Quartus Analysis & Synthesis, Fitter, TimeQuest, a device utilization/Fmax report, a generated `.sof`, or physical board programming.
