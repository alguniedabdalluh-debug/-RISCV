# Source and verification status

Updated: 2026-12-08

## Latest repository and RTL states

- Exact tested repository head: `4cad0633ea20a1fdc9f2eab4bcb1e8b1174295c7`, branch `feature/mmio-i2c-controller`.
- Latest full CI: [#671](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47953609231), **7/7 PASS** on that exact head.
- Last RTL-changing payload: `7bba5171672f4875fdb07d5ea5f517ccdcbff67a`, [CI #626](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47941355536), 7/7 PASS. No RTL changes occurred after that payload through CI #671.
- CI #671 confirms: 11 required library files, 53 instruction rows (39 selected RV32I, 8 RV32M, 6 Zicsr), 102 validation rows, synchronized CSV copies and valid internal links.
- The I2C branch contains `rtl/i2c_master_mmio.sv`, `rtl/rv32_mmio_i2c_demo_top.sv`, standalone and CPU integration testbenches, a 66-instruction demonstration firmware image and a deterministic image generator.
- Icarus standalone I2C and CPU/sensor-BFM end-to-end regressions passed; strict Verilator, Yosys, FPGA-demo, Formal CSA and both Sail/DII jobs also passed.
- Development branch is unmerged. `main` remains at a separate earlier head and does not include the I2C integration.

## Active RTL

- `rtl/rv32im_zicsr_singlecycle_core.sv`: 32-bit single-cycle core, selected RV32I, RV32M, Zicsr, Machine-mode traps/interrupts, counters, and MRET.
- `rtl/rv32m_booth_radix4.sv`: combinational modified radix-4 Booth multiplier for MUL/MULH/MULHSU/MULHU.
- `rtl/rv32_fpga_demo_top.sv`: board-neutral FPGA demo with 256 × 32-bit instruction ROM, 16K × 32-bit data RAM, synchronized reset release, and explicit access-fault signaling.
- `rtl/rv32_dii_endpoint_top.sv`: simulation-only instruction-injection endpoint, excluded from FPGA synthesis.

## Project baseline

- 53 counted instructions: 39 selected RV32I (FENCE excluded), 8 RV32M, 6 Zicsr.
- MRET is additional Machine control, outside the 53.
- SystemVerilog; Intel Quartus is the intended FPGA tool.
- Board/device is not selected.
- The core currently requires combinational instruction/data read ports and synchronous byte-strobe writes.

## Direct DUT/Sail differential limits

The repository DII endpoint sends each injected instruction to the DUT and Sail 0.13.1 and compares execution packets. The current bounded campaign includes 26,238 matching events, randomized branch/memory/ALU coverage and synchronous trap/MRET cases. The endpoint leaves its asynchronous interrupt flag at zero; external interrupt behavior is covered by separate local tests for synchronizer, MEIE/global-MIE masking, trap stacking, MRET and deassertion/no retrigger.

The endpoint is a repository-owned simulation adapter, not the upstream TestRIG vengine. These are bounded deterministic tests, not exhaustive state-space proof or official RISC-V ACT certification.

## FPGA physical implementation blocker

The demo uses 16,384 × 32-bit data RAM (524,288 bits / 512 Kib) plus a 256 × 32-bit ROM (8,192 bits). Intel MAX 10 M9K and Cyclone IV M9K memories are synchronous and do not support asynchronous/unregistered memory inputs. Both reviewed candidate families therefore share a memory-latency mismatch with the current single-cycle combinational read interface.

See [ADR-002](ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md) and [Issue #13](https://github.com/alguniedabdalluh-debug/-RISCV/issues/13). No Quartus Analysis & Synthesis, Fitter, TimeQuest, utilization/timing closure, .sof generation or physical board programming has been performed. DE0-Nano is currently listed out of stock with estimated availability 2027-01-15; DE10-Lite has a vendor-listed USD 140 base price before shipping. Yemen shipping remains unverified and the all-in USD 140 budget is not proven for either board.

## Remaining verification boundaries

- Bounded simulation is not exhaustive across all 32-bit encodings/operand combinations.
- No full-core formal equivalence or full-core formal ISA proof exists.
- The formal proof remains limited to Booth CSA sum-preservation.
- No official RISC-V ACT certification or upstream TestRIG vengine run is claimed.
- No asynchronous interrupt injection in direct DII; local directed interrupt tests cover the single external MEIP input.
- No Quartus compile, Fitter, TimeQuest, programming file, or physical FPGA demonstration.
- No supervisor/user mode, PMP, MMU, cache, debug module, NMI, bus wait/ready-valid, timer/software interrupt controller, or external MMIO fabric is implemented.
- Multiplier and divider are combinational; target-device critical path and Fmax remain unknown.

## Review chain

- PR #8: CSR/MIP/counter/mandatory-CSR hardening.
- PR #10: direct Sail memory payload testing.
- PR #11: MEIE/global-MIE masking coverage.
- PR #12: full-core ALU/RV32M stress, decoder fuzz, DII expansion, and project library.

All remain Draft/unmerged pending explicit review and acceptance.
