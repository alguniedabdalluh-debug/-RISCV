# Source and verification status

Updated: 2026-12-04

## Latest verification snapshot — exact source head passed

The active stacked verification branch is PR #12, based on PR #11, #10 and #8. Exact tested head `346a153295ef042d9c148169ce6bdcfe2ef86e39` passed all seven GitHub Actions jobs in [run #47369857458](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47369857458).

- Full-core ALU differential: 190,000 checked results (10,000 vectors for each of ten selected R-type and nine selected I-type operations).
- Full-core RV32M differential: 100,000 checked results (12,500 operand pairs through each of the eight operations).
- Decoder/X-safety fuzz: 10,000 deterministic 32-bit instruction words; no X/Z detected on monitored decode, control, data, address, GPR or machine-state signals; x0 remained zero; faulting/illegal instructions had no register, CSR or memory write side effects.
- Booth multiplier: 401,024 signedness comparisons.
- Direct DUT/Sail 0.13.1 DII tandem: 26,238 matching injected instruction events.
- Direct tandem additions: 512 deterministic random ALU/M operations across four seeds; 2,048 random operand pairs across all six conditional branches; 1,024 unique memory word addresses and 1,024 distinct nonzero payloads across all 16 pages and both halves of 64 KiB.
- EndOfTrace reset: 2,058-instruction probe rereads all 1,024 written words and confirms zero after reset; it also checks PC/order and GPR/CSR state.
- Remaining jobs in the same CI all passed: Verilator strict lint, Yosys structure/no-latch, FPGA demo system simulation, Sail trace replay, and Booth CSA invariant.

PR #12 adds tests and documentation; it does not modify synthesizable RTL. The current review chain is Draft and unmerged.

## Physical FPGA memory feasibility — open blocker

The current single-cycle core requires combinational instruction/data-memory reads. The board-neutral FPGA top instantiates a 16K x 32-bit asynchronous-read data RAM (524,288 bits / 512 Kib) and a 256 x 32-bit instruction ROM. Intel MAX 10 M9K embedded blocks implement fully synchronous SRAM modes and do not support asynchronous unregistered memory inputs; the current RAM therefore cannot be assumed to map to M9K without changing the interface or using another memory implementation. The board's SDRAM is synchronous external memory and requires a latency-aware controller.

See [ADR-002](ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md). Until a memory/latency choice, exact FPGA part and board are selected, there is no Quartus fit, timing result, .sof or board bring-up. DE10-Lite and DE0-Nano vendor base prices do not establish a Yemen delivered price within the USD 140 all-in budget.


## Latest verification snapshot — exact source head passed

The active stacked verification branch is PR #12, based on PR #11, #10 and #8. Exact tested source head `309ddf32c99034747e1760f5b8db60f52c850297` passed all seven GitHub Actions jobs in [run #47367954602](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47367954602).

- Full-core ALU differential: 190,000 checked results (10,000 vectors for each of ten selected R-type and nine selected I-type operations).
- Full-core RV32M differential: 100,000 checked results (12,500 pairs through each of eight operations).
- Booth multiplier: 401,024 signedness comparisons.
- Direct DUT/Sail 0.13.1 DII tandem: 26,238 matching injected instruction events.
- Direct tandem additions: 512 deterministic random ALU/M operations across four seeds; 2,048 random operand pairs across all six conditional branches; 1,024 unique memory word addresses and 1,024 distinct nonzero payloads across all 16 pages and both halves of 64 KiB.
- EndOfTrace reset: 2,058-instruction probe rereads all 1,024 written words and confirms zero after reset; it also checks PC/order and GPR/CSR state.
- Remaining jobs in the same CI all passed: Verilator strict lint, Yosys structure/no-latch, FPGA demo system simulation, Sail trace replay, and Booth CSA carry-save invariant.

PR #12 adds tests/docs and changes no synthesizable RTL. The current review chain is Draft and unmerged.

## Verification limits and physical implementation status

- Randomized and directed campaigns are bounded; no single complete architectural suite exhaustively proves every encoding/state transition.
- No full-core formal equivalence proof exists. The formal proof currently present is limited to the Booth carry-save reduction sum-preservation invariant.
- The direct DII endpoint is project-specific and simulation-only. It is not the upstream TestRIG vengine and is not official RISC-V ACT certification.
- The DII endpoint leaves its asynchronous interrupt packet flag clear. External interrupt masking/acceptance/deassertion/MRET behavior is covered by local self-checking testbenches, not direct Sail interrupt injection.
- No Quartus Analysis & Synthesis, Fitter, TimeQuest, device utilization, timing slack, Fmax, or .sof generation has been run.
- The exact FPGA part/board is not selected; the QSF intentionally omits device, pins, I/O standards and clock constraints.
- Combinational ROM/RAM reads can prevent embedded block-RAM inference. Final resource mapping and timing must be measured with the selected FPGA and Quartus.
- No physical board programming or bring-up has occurred.


## Current verified branch head
- PR #8 draft head `494b5bf241e9e5dc1e4039a127f4280f9bdc33e0` passed all seven jobs in CI #477.
- The FPGA reset-release synchronizer passed the system-level test in CI #476.
- Instruction/data memory access-fault traps and their five directed priority/side-effect scenarios passed in CI #477.
- CSR write intent, mandatory machine CSRs/mconfigptr, MIP permissions, and machine counters passed in CI #475.

Updated: 2026-12-03

## Approved design target
- 32-bit single-cycle RISC-V processor implemented in SystemVerilog.
- Selected profile: 39 selected RV32I instructions (FENCE excluded), eight RV32M instructions, and six Zicsr operations: 53 instructions total.
- MRET is an additional machine-control instruction and is not counted in the 53.
- Intel Quartus is the intended FPGA toolchain. The FPGA board and exact device remain unselected.

## Active RTL
- `rtl/rv32im_zicsr_singlecycle_core.sv`: single-cycle core, configurable reset vector, selected RV32I operations, RV32M, Zicsr, machine-mode exception/interrupt handling, and MRET.
- `rtl/rv32m_booth_radix4.sv`: combinational radix-4 modified Booth multiplier used for MUL, MULH, MULHSU, and MULHU.
- `rtl/rv32_fpga_demo_top.sv`: board-neutral FPGA demonstration top with synchronized reset release, explicit out-of-range instruction/data access-fault signaling, a 256 x 32-bit instruction ROM, and 16K x 32-bit data RAM (64 KiB).
- `rtl/rv32_dii_endpoint_top.sv`: simulation-only direct instruction-injection endpoint; it disables fetch faults for injected instructions and checks the 64 KiB data window. This is deliberately not included in the FPGA Quartus source set.

## Firmware and FPGA project
- `firmware/demo.hex`: 19-word demonstration program; 18 RV32I instructions retire and the final instruction loops at the terminal PC.
- `tb/tb_fpga_demo_top.sv`: self-checking system test for arithmetic, word and byte-lane memory access, final RAM word, x0, reset vector, retirement count, and RAM retention.
- `RISCV_FPGA_Demo.qpf/.qsf`: Quartus starter project. It includes RTL and firmware HEX assignments but intentionally omits DEVICE, pin, I/O-standard, and clock-period constraints until a board is selected.
- The core's current memory contract uses combinational instruction/data reads and synchronous byte-strobe writes. Embedded block-RAM inference is not claimed.

## Test and tool inventory
- Icarus Verilog: core smoke, RV32M, randomized RV32I ALU, trap/CSR/MRET/interrupt, Zicsr, memory access-fault priority, extended RV32I, and Booth testbenches.
- Verilator: strict core lint, independent Booth simulation, FPGA demo system simulation, and the C++-backed DII endpoint.
- Python: independent Booth arithmetic reference, retirement-trace reference checks, Sail DII trace replay, and direct DUT/Sail tandem comparison.
- Yosys: hierarchy/elaboration, structural checks, generic synthesis, and no-latch checks.
- Yosys-SMTBMC/Z3: formal proof of the Booth carry-save reduction sum-preservation invariant only.
- GTKWave command-line tools: VCD/FST conversion and signal-name integrity checks; this is not a claim of manual GUI waveform inspection.

## Direct DUT/Sail DII verification
The simulation-only endpoint receives a 32-bit instruction directly from the host, executes one core clock, and returns an 88-byte RVFI-DII v1 execution packet over TCP. Its data memory is 64 KiB at 0x80000000. EndOfTrace resets PC, GPRs, CSRs, counters, and all 16,384 memory words.

The deterministic tandem stream compares 441 injected instructions against Sail 0.13.1:
- selected demo firmware;
- all 19 selected R/I register and immediate RV32I ALU operations;
- all eight RV32M operations and directed division/multiplication corner cases;
- all six Zicsr operations;
- all six conditional branch types in taken and not-taken cases;
- JAL, JALR, LUI, and AUIPC;
- 128 seeded random register-ALU/RV32M instructions;
- 64 unique store/load round trips across all 16 pages and both halves of the 64 KiB memory, with byte/halfword lane placement;
- four synchronous trap/MRET scenarios: instruction-address misalignment, illegal instruction, EBREAK, and ECALL from M-mode.

The DII seed is 0x0D11C0DE. Sail 0.13.1 is run with compressed support disabled through `scripts/sail_rv32im_ialign32_override.json`; the script verifies IALIGN=32 before starting the tandem session. The emitted ISA string also advertises additional extensions beyond the DUT's selected profile; the generated stream covers only the selected RV32I/RV32M/Zicsr subset. A separate 138-instruction EndOfTrace probe checks the reset PC/order, general registers, mscratch, the first/middle/final firmware RAM words, and all 64 distinct words written by the previous memory stress. Since Sail 0.13.1 does not populate rs1/rs2 data in its current DII v1 packet, the endpoint's source-register address/data fields are validated against a scoreboard formed from Sail-validated destination results.

GitHub Actions run [#441](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47154434104), RTL/test commit `f9d7ffbb97cafb65e41f42229a048a2d7d50b9ac`, passed all seven jobs. The DII comparison reported 441 direct instruction matches and 138 reset-probe matches. Data-address-misaligned behavior is not part of the Sail tandem campaign because the RISC-V execution environment can permit or trap those accesses; this DUT's chosen trap policy is instead checked in `tb_trap_csr.sv`. The direct endpoint does not inject asynchronous interrupts, so its DII `intr` field remains zero.

Icarus reports non-fatal `@*` array-sensitivity notices for some arrays; strict Verilator `-Wall` lint passed. This is not a warning-free toolchain claim.

This is a bounded direct tandem campaign, not exhaustive verification of all possible instruction streams. The endpoint is not the upstream TestRIG vengine and its passing result is not RISC-V ACT certification.

## Current verification boundaries
- The complete selected 53-instruction profile has not been proven by one exhaustive independent architectural suite.
- No full-core formal equivalence, full multiplier formal equivalence, or complete RVFI implementation has been established.
- Synchronous exception/interrupt behavior has directed local testbench coverage, but has not yet been fully compared instruction-by-instruction with Sail in the direct DII path.
- Random instruction streams are seeded and bounded; they do not cover all 32-bit inputs or all memory addresses.
- No Quartus Analysis & Synthesis, Fitter, TimeQuest timing analysis, device utilization, Fmax, or timing closure has been run.
- No .sof programming image or physical FPGA bring-up has been produced.
- No actual FPGA board/device has been selected; no pinout, I/O standard, clock frequency, or external memory interface can be finalized yet.
- The project target and repository profile are both exactly 53 instructions: 39 selected RV32I (FENCE excluded), eight RV32M, and six Zicsr operations. MRET is additional machine-control behavior and is not counted in the 53.

## Current branch / review status
- Active hardening PR #8: [Draft PR #8](https://github.com/alguniedabdalluh-debug/-RISCV/pull/8), branch `quality/rv32-csr-write-intent`; latest tested commit is `494b5bf241e9e5dc1e4039a127f4280f9bdc33e0`.
- `feature/booth-radix4-multiplier`: Booth multiplier implementation and existing RTL verification baseline.
- `feature/fpga-demo-system`: FPGA demo top, memories, firmware, testbench, and Quartus starter files; tracked by Draft PR #5.
- `feature/test-rig-dii-endpoint`: separate simulation-only DII endpoint, TCP server, and direct Sail tandem tests; this branch is a verification extension on top of the FPGA demo branch.
- Draft PR #6 tracks the DII extension against `feature/fpga-demo-system`; PR #3, PR #5 and PR #6 are all open and unmerged.

## Next high-value engineering gates
1. Extend direct DII to inject asynchronous interrupts and compare interrupt entry, CSR state, vectored `mtvec`, and MRET return with a matched Sail platform configuration; the current DII endpoint deliberately leaves `intr=0`.
2. Grow randomized programs/operand coverage beyond the current 128 seeded mixed ALU/M instructions and 64 memory round trips; add more seeds and machine-readable coverage summaries.
3. Review all 53 selected instruction rows against RTL decode and per-test evidence; the validation matrix now distinguishes bounded PASS, PARTIAL, NOT RUN, and FUTURE requirements.
4. Select an FPGA board within the project budget, then confirm exact device, on-chip memory capacity, I/O voltage, oscillator frequency, pinout, reset/LED wiring, and external memory requirements.
5. Run Quartus Analysis & Synthesis, Fitter, and TimeQuest on the selected part; document RAM inference, resource utilization, critical path, slack, and achievable clock frequency.
6. Generate the programming file and complete physical board tests only after the device constraints, fit, and timing results pass.
