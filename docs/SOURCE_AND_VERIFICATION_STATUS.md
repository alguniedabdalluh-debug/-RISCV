# Source and verification status

Updated: 2026-12-07

## Latest completed CI baseline

The latest completed all-green verification run currently recorded is [GitHub Actions #47372653230](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47372653230), exact tested head `da87f4889d0724150196d334e2a69fbfae6fcb1f`, **7/7 jobs successful**.

The CI evidence includes:

- Approved ISA matrix guard: exactly 53 unique operations (39 selected RV32I, 8 RV32M, 6 Zicsr); FENCE excluded; MRET excluded from the 53 count.
- Full-core ALU differential: 190,000 checked results, 10,000 vectors for each of ten R-type and nine I-type operations.
- Full-core RV32M differential: 100,000 checked results, 12,500 operand pairs through each of the eight operations.
- Decoder known-state fuzz: 10,000 deterministic random 32-bit instruction words; checked control/data/address/trap signals, GPR and machine state for X/Z, x0 hardwiring, and suppression of write side effects from illegal/faulting instructions.
- Booth reference/testbench: 401,024 signedness comparisons (100,256 operand pairs × four signedness modes).
- Direct DUT/Sail 0.13.1 tandem: 26,238 matched execution events.
- DII stimulus: 512 fixed-seed ALU/M random instructions; 2,048 random operand pairs × six branch conditions; 1,024 unique memory addresses and distinct nonzero payloads; 2,058-instruction EndOfTrace reset probe that rereads all 1,024 memory locations and checks zero.
- All seven jobs passed: Icarus, Sail RVFI-DII replay, direct DUT/Sail tandem, Verilator lint, Yosys structural/no-latch, FPGA demo system, Booth CSA invariant.

PR #12 and its prerequisite review chain remain Draft/unmerged. The current documentation/library commits after the tested head do not modify synthesizable RTL, but the repository's exact newest head still requires a fresh CI run before claiming that exact head passed.

## Active RTL

- `rtl/rv32im_zicsr_singlecycle_core.sv`: 32-bit single-cycle core, selected RV32I, RV32M, Zicsr, Machine-mode trap/interrupt behavior, machine counters, and MRET.
- `rtl/rv32m_booth_radix4.sv`: combinational modified radix-4 Booth multiplier for MUL/MULH/MULHSU/MULHU.
- `rtl/rv32_fpga_demo_top.sv`: board-neutral FPGA demo with 256 × 32-bit instruction ROM, 16K × 32-bit data RAM, synchronized reset release, and explicit out-of-range access-fault signaling.
- `rtl/rv32_dii_endpoint_top.sv`: simulation-only instruction-injection endpoint used for direct DUT/Sail comparison; excluded from FPGA synthesis.

## RISC project library integrity

The new `مشروع RISC/` folder contains ten required files: seven Arabic engineering notes, an index README, and two standalone CSV matrices. `scripts/check_risc_library.py` is now included in the Icarus CI job; it verifies required files, exact 53-instruction counts/groups, field-for-field equality between source and library CSV matrices, the validation-row minimum, and internal links in the library index. This protects the folder against documentation/matrix drift. The new check has been added to the workflow and awaits a completed run on the latest source head.

## Project baseline

- 53 counted instructions: 39 selected RV32I (FENCE excluded), 8 RV32M, 6 Zicsr.
- MRET is an additional machine-control instruction outside the 53.
- SystemVerilog RTL; Intel Quartus is the intended implementation tool.
- Board/device selection remains open.
- The current core expects combinational instruction/data read ports and synchronous byte-strobe writes.

## Direct DUT/Sail differential limits

The custom DII endpoint and Sail 0.13.1 compare instruction execution packets directly. Its current tested campaign includes the 26,238 matching instruction events described above, randomized branch/memory/ALU coverage, and synchronous traps/MRET. The DII endpoint sets its interrupt flag to zero; asynchronous interrupt injection is not included in this path. Local testbenches cover external interrupt synchronization, MEIE and global MIE masking, trap stacking, MRET, and no retrigger after deassertion.

The DII server is a repository-owned simulation adapter, not the upstream TestRIG vengine. The campaign is bounded and deterministic; it is not exhaustive over all instruction streams or architectural states.

## FPGA physical implementation blocker

The 64 KiB data array contains 524,288 bits (512 Kib), and the 256 × 32-bit ROM adds 8,192 bits (8 Kib), for 532,480 raw memory bits in total.

Intel MAX 10 M9K and Cyclone IV M9K embedded memory implement synchronous SRAM and do not support asynchronous/unregistered memory inputs. This affects both reviewed board candidates: DE10-Lite (MAX 10 10M50) and DE0-Nano (Cyclone IV EP4CE22). Therefore the existing asynchronous-read memories cannot be assumed to map into embedded M9K while preserving the current single-cycle contract.

See [ADR-002](ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md) and [Issue #13](https://github.com/alguniedabdalluh-debug/-RISCV/issues/13). No Quartus Analysis & Synthesis, Fitter, TimeQuest, utilization/timing closure, .sof generation, or physical board programming has been performed. DE0-Nano is currently listed out of stock until an estimated 2027-01-15 availability; DE10-Lite has a listed USD 140 base price before shipping. Shipping to Yemen is unverified, and the all-in USD 140 ceiling is not proven for either board.

## Remaining verification boundaries

- Bounded simulation and differential checking are not exhaustive instruction/state-space proof.
- No full-core formal equivalence or full-core formal ISA proof exists.
- The current formal proof is limited to the Booth carry-save reduction sum-preservation invariant.
- No official RISC-V ACT certification or upstream TestRIG vengine run is claimed.
- No asynchronous interrupt injection in the DII endpoint; local directed interrupt tests cover the implementation's single external MEIP input.
- No Quartus compile, Fitter, TimeQuest, bitstream, or physical FPGA demonstration.
- The core has no supervisor/user mode, PMP, MMU, cache, debug module, NMI, bus retry/ready-valid, timer/software interrupt controller, or external MMIO fabric.
- Multiplier and divider are combinational; target-device critical path and Fmax remain unknown.

## Review chain

- PR #8: CSR/MIP/counter/mandatory-CSR hardening.
- PR #10: expanded direct Sail memory payload testing.
- PR #11: independent MEIE and global MIE mask coverage.
- PR #12: full-core ALU/RV32M stress, decoder fuzz, branch/memory expansion and documentation/library.

All remain Draft/unmerged until reviewed and explicitly accepted.
