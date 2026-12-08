# MASTER HANDOFF — RISC-V Graduation Project
**Last synchronized:** 2026-12-08  
**Repository:** https://github.com/alguniedabdalluh-debug/-RISCV  
**Base development branch:** `feature/mmio-i2c-controller` at `4cad0633ea20a1fdc9f2eab4bcb1e8b1174295c7`  
**Active hardening branch:** `audit/engineering-audit-2026-12-08` at `4a1315b6e971838289a1d282456fe4ad5accf5f4`  
**PR:** [#17 — Draft, targets feature/mmio-i2c-controller](https://github.com/alguniedabdalluh-debug/-RISCV/pull/17)  
**Latest PR candidate CI:** [#700 — PASS 7/7](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971177199)  
**Documentation sync CI:** [#701 — PASS 7/7](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971708245) on head `803fe1ef42c3f422219e9619517edf2aa17ab82f`  


> Read this file first when continuing the project in a new conversation. Do not assume unmerged Draft PRs are part of main. Do not claim physical FPGA completion.

## Official registration-form scope — read before any FPGA planning

The approved 2026/2027 form states that a DE10-Lite FPGA prototype connected to a physical sensor is **optional** and conditional on hardware availability. Do not treat board purchase, Quartus Fitter/TimeQuest, SOF generation, programming, or physical sensor measurement as mandatory graduation acceptance gates.

Mandatory work is: synthesizable 32-bit RV32IM RTL; complete RV32I base plus RV32M; Machine-mode hardware interrupts; PC control interface; UART debugging/data transfer; verified testbenches/waveforms for CPU, interrupts and peripherals; and a bare-metal C application built using RISC-V GCC for RV32IM.

Current checked evidence exposes four core gaps that must remain visible:
- FENCE is excluded from the 39-instruction RV32I subset, so full RV32I is not yet met.
- No UART RTL/testbench was found in the checked repository tree.
- The PC control interface is not identified in the RTL; its intended protocol needs definition.
- No C application built with RISC-V GCC is present; the current 66-instruction I²C demonstration is a purpose-built firmware image, not GCC-built C.

I²C itself has a tested digital path through MMIO and a stateful sensor BFM, including peripheral IRQ, ISR/W1C and MRET. This is not a physical sensor result. Generic Yosys checks support RTL synthesis readiness, but no Intel board fit is required by the form.

See [the official requirement-to-evidence matrix](APPROVED_FORM_REQUIREMENTS_2026-12-08.md). Historical board-related plans remain as optional engineering notes, not acceptance criteria.


## 0. Latest repository and verification snapshot

GitHub Actions #671 (run `47953609231`) completed **7/7 PASS** on exact head `4cad0633ea20a1fdc9f2eab4bcb1e8b1174295c7` in branch `feature/mmio-i2c-controller`.

The seven successful jobs were Icarus simulation, strict Verilator lint, FPGA demo system, Yosys structural check, formal Booth CSA invariant, direct DUT/Sail DII tandem, and Sail RVFI-DII reference replay. The Icarus log explicitly confirms:
- ISA guard: 53 unique instructions (39 selected RV32I, 8 RV32M, 6 Zicsr), with FENCE excluded and MRET outside the count.
- Project-library guard: 11 required files, 53 instruction rows, 102 validation rows, synchronized CSV copies and valid internal README links.
- Standalone I2C MMIO protocol regression: START/repeated START/STOP, 7-bit W/R addressing, ACK/NACK, clock stretching, timeout, IRQ W1C, reserved-bit masks, byte strobes, BUSY/configuration guards, 16 deterministic writes and reset during a byte.
- Firmware regeneration produced 66 instructions and matched the checked-in HEX.
- CPU/MMIO/I2C/sensor-BFM integration passed: sensor register `0x02` returned `0x5A` to `x5`; peripheral interrupt service, ISR W1C and MRET were checked.

Last RTL-changing payload: `7bba5171672f4875fdb07d5ea5f517ccdcbff67a` (CI #626, 7/7). Subsequent commits through CI #671 changed documentation/workflow/artifact synchronization only. The I2C implementation is on this development branch, not in `main`.

The CI results establish bounded digital verification only. They do not establish Quartus fitting, timing closure, board pin/electrical integration, a generated `.sof`, or physical FPGA/sensor operation. See [the Arabic engineering audit](ENGINEERING_AUDIT_2026-12-08_AR.md).

## 0A. Latest engineering hardening — PR #17 / CI #700

The audit branch adds three verified engineering corrections without modifying the CPU core, its ISA, CSR logic or Booth datapath:

1. **I2C default divider uses ceiling arithmetic.** The FSM uses `CLKDIV + 1` system-clock cycles per SCL half-period. The reset default now rounds the ideal half-period upward, preventing SCL from exceeding the requested nominal frequency when the ratio is fractional. Regression values: 50 MHz/400 kHz → divider 62; 50 MHz/100 kHz → 249; 1 MHz/100 kHz → 4.
2. **Firmware ROM initialization length is explicit.** `IMEM_WORDS` remains 128 for the ROM aperture; `IMEM_INIT_WORDS` defaults to 66 for the generated firmware image. ROM is NOP-filled before loading only the initialized range. The non-fatal “Not enough words” warning is no longer present in the integration log.
3. **Active-byte timeout and recovery are tested.** The standalone I2C regression stretches SCL during the address-byte high phase, checks abort/output release/BUS_ACTIVE clearing/sticky TIMEOUT and DONE, clears IRQ status using W1C, then verifies a fresh START/STOP can proceed after SCL is released.

CI #700 passed all seven jobs on the PR #17 merge candidate. Its Icarus job passed existing core regressions, 401,024 Booth signedness comparisons, standalone I2C protocol checks, the new divider test, firmware regeneration, and end-to-end CPU/MMIO/I2C/Sensor BFM/IRQ/MRET integration. Verilator, Yosys, formal CSA, FPGA demo and both Sail/DII checks also passed.

This verifies a bounded digital candidate in a Draft PR. It does **not** certify that the audit-branch source is in `main`, and does not establish Questa execution, device-specific Quartus fitting/timing, SOF generation, or physical board/sensor behavior. Keep PR #17 Draft until reviewed and merged deliberately.


## 1. Executive status

The project now has a verified digital processor baseline and a first fully exercised I2C sensor communication path.

The key newly closed milestone is the end-to-end simulated sequence:
**RISC-V firmware -> CPU data port -> MMIO decode -> I2C master FSM -> open-drain digital bus -> stateful sensor-register BFM -> RXDATA -> CPU register -> peripheral IRQ -> Machine ISR -> W1C -> MRET.**

The CPU loaded sensor register 0x02 and received 0x5A into x5. The integration test checked machine external interrupt cause 0x8000000B, IRQ deassertion after W1C, MRET restoration, one interrupt only, and bus release after STOP.

The controller also passed a standalone protocol regression covering START, repeated START, STOP, 7-bit write/read address bytes, byte writes/reads, ACK/NACK, clock stretching, timeout, sticky status/W1C, reserved-bit masks, byte strobes, active-bus configuration locking, rejected BUSY writes, 16 seeded pseudo-random write bytes, and asynchronous reset during a byte transfer.

**This is a digital simulation result with a testbench sensor. It is not a physical sensor or FPGA board demonstration.**

## 2. Authoritative project target

The graduation-project title from the approved form is:
“Design and Simulation of a 32-bit RISC-V RV32IM Microcontroller with Hardware Interrupts and I2C Sensor Communication.”

The approved work direction is a 32-bit RISC-V microcontroller with hardware interrupts and I2C sensor communication. The current RTL implementation profile is intentionally narrower than the full named standards:
- 39 selected RV32I instructions (FENCE excluded)
- eight RV32M instructions
- six Zicsr operations
- total = 53 matrix instructions
- MRET is additionally implemented for machine trap return and is not included in the count.

Do not call this a fully compliant RV32IM implementation without qualification. Use “selected RV32I subset + RV32M + Zicsr subset, with MRET” or equivalent precise language. FENCE and FENCE.I are not implemented in the selected profile.

The current processor is a single-cycle SystemVerilog core. It is not a multi-cycle T1–T5 controller. Earlier Micro-operations/assembler coursework sources must not silently redefine the current RISC-V core architecture.

## 3. Repository state and branch rules

Exact tested branch/head:
- Branch: \`feature/mmio-i2c-controller\`
- SHA: \`7bba5171672f4875fdb07d5ea5f517ccdcbff67a\`
- CI run: #626, workflow run ID \`47941355536\`
- Result: all seven workflow jobs succeeded.

The new I2C branch contains the I2C peripheral, MMIO system wrapper, firmware, BFM tests and test workflow. The branch is not merged into \`main\`.

The PR chain in this repository contains multiple Draft PRs, including:
- PR #12: full-core randomized ALU/RV32M verification
- PR #14: compact logic memories for the single-cycle FPGA demo
- PR #15: corrected formal probes for the Booth CSA invariant
- PR #16: an earlier library refresh that explicitly predates I2C/MMIO and therefore says I2C was not yet implemented.

These PRs are unmerged. Never treat their contents as part of main unless a merge is verified. Do not merge the I2C branch automatically. Keep the I2C change reviewable as a separate stacked Draft PR after the docs/matrices are synchronized and exact-head CI is rerun.

## 4. Processor architecture baseline

### 4.1 Core and ISA
- RTL top: \`rtl/rv32im_zicsr_singlecycle_core.sv\`
- 32-bit data path and 32 integer registers; x0 hard-wired to zero.
- One normal instruction retires on an active clock edge; trap entry changes control state instead of committing ordinary effects.
- 53 selected instruction matrix: 39 RV32I subset + 8 RV32M + 6 Zicsr.
- MRET is extra machine control.
- Harvard instruction/data memory ports, combinational reads, synchronous writes, and four byte strobes.
- Core interface has no wait/ready/valid/retry signal and no variable-latency bus handshake.
- One active-high level-sensitive external interrupt pin enters a two-flop synchronizer in the core.
- Machine CSRs include mstatus, mie, mtvec, mscratch, mepc, mcause, mtval, mip read view, machine/user counter views, and mandatory ID/configuration read views according to the documented policy.
- The current MISA read view is hardwired zero; this is a documented limitation and does not advertise the implemented subset.

### 4.2 RV32M multiplier and divider
- \`rtl/rv32m_booth_radix4.sv\` is a combinational radix-4 modified Booth multiplier.
- Supports four signedness combinations required by MUL/MULH/MULHSU/MULHU.
- The Booth unit has 17 recoding groups and a six-level carry-save reduction tree with one final carry-propagate adder.
- Standalone regression compares 401,024 results (100,256 operand pairs × four signedness modes).
- The CSA formal property proves modular sum-preservation across the reduction tree only. It is not a proof of Booth recoding correctness, complete multiplier equivalence, or full-core equivalence.
- Division/remainder remains combinational and is a timing risk in a single-cycle design.

## 5. I2C/MMIO design

### 5.1 Files
- \`rtl/i2c_master_mmio.sv\`: synthesizable single-controller 7-bit open-drain I2C master and MMIO register bank.
- \`rtl/rv32_mmio_i2c_demo_top.sv\`: system wrapper around the existing core, instruction ROM, 64-word RAM, MMIO decode, I2C, and interrupt OR.
- \`tb/tb_i2c_master_mmio.sv\`: standalone protocol BFM and self-checking stress test.
- \`tb/tb_rv32_mmio_i2c_demo_top.sv\`: CPU/system test with a stateful I2C sensor-register BFM.
- \`firmware/i2c_mmio_demo.hex\`: 66 instructions, generated deterministically.
- \`firmware/i2c_mmio_demo.S.md\`: annotated listing and bus sequence.
- \`scripts/make_i2c_mmio_demo.py\`: demonstration-specific instruction encoder, not a general assembler.
- \`docs/I2C_MMIO_INTERFACE.md\`: authoritative register map, electrical semantics, test evidence and feature limits.

### 5.2 Address map
I2C base is 0x40000000:
| Offset | Register | Definition |
|---:|---|---|
| 0x00 | CTRL | bit 0 ENABLE |
| 0x04 | STATUS | bit0 BUSY, bit1 DONE, bit2 NACK, bit3 TIMEOUT, bit4 CMD_ERR, bit5 BUS_ACTIVE |
| 0x08 | TXDATA | 8-bit TX value, low byte lane only |
| 0x0C | RXDATA | 8-bit RX result, zero-extended on 32-bit read |
| 0x10 | CLKDIV | 16-bit non-zero divider; only when bus idle |
| 0x14 | TARGET | 7-bit address; only when bus idle |
| 0x18 | CMD | commands 1..6 in bits[2:0], READ ACK selection in bit8 |
| 0x1C | IRQ_EN | bit0 DONE, bit1 NACK, bit2 TIMEOUT, bit3 CMD_ERR |
| 0x20 | IRQ_STATUS | bit0 live IRQ, bits1..4 sticky causes; W1C |

Command encoding:
- 1 START/repeated START
- 2 STOP
- 3 WRITE TXDATA
- 4 READ one byte; bit8=1 ACK, bit8=0 NACK
- 5 send TARGET address with W=0
- 6 send TARGET address with R=1

For TARGET=0x50, address bytes are 0xA0 (write) and 0xA1 (read).

### 5.3 Electrical model and clock
The controller only pulls SCL/SDA low or releases them. It never drives a high value. The board-level integration must create proper bidirectional open-drain pads and pull-ups and feed resolved pin values back to scl_in/sda_in. The testbench \`tri1\` pull-ups are ideal digital models, not analog signal-integrity models.

SCL and SDA pass through two-flop synchronizers. Clock stretching is handled by waiting for synchronized SCL-high in high phases, bounded by TIMEOUT_CYCLES.

The firmware demo is parameterized for 50 MHz and nominal 100 kHz Standard-mode. CLKDIV=249 gives 250 system-clock ticks per half-cycle (nominal 5 us low + 5 us high). This does not prove physical rise/fall times or device compliance on a real bus.

### 5.4 CPU firmware / sensor transaction
The stateful sensor model has a register map and preloads register 0x02 with 0x5A:
1. START
2. address 0xA0
3. write pointer 0x02
4. repeated START
5. address 0xA1
6. read one byte
7. master NACKs final byte
8. STOP
9. CPU reads RXDATA to x5 (0x5A)
10. DONE interrupt fires; ISR W1C-clears the source, waits for synchronizer propagation, then MRET.

The system test checks x5=0x5A, mcause=0x8000000B, MIE restored, no second trap, I2C IRQ deasserted, BUS_ACTIVE=0, and resolved bus levels high after STOP.

## 6. Exact verification results

### 6.1 Latest exact-head CI #626
Workflow: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47941355536  
Exact SHA: \`7bba5171672f4875fdb07d5ea5f517ccdcbff67a\`  
Result: **7/7 success**

Seven successful jobs:
1. Icarus simulation
2. Verilator strict lint
3. FPGA demo system
4. Formal CSA invariant
5. Direct DUT/Sail DII tandem
6. Yosys structural check
7. Sail RVFI-DII trace replay

The Icarus job logs explicitly contain:
- PASS I2C standalone with masks/strobes, START/repeated START/STOP, 7-bit address W/R, byte scoreboard, 16 seeded writes, ACK/NACK, clock stretching, timeout, IRQ W1C, and mid-byte reset.
- Random payload seed C0FFEE17 and count 16.
- Firmware generator wrote 66 instructions.
- PASS RV32 MMIO/I2C integration with CPU firmware, sensor address/pointer, repeated START, RXDATA, peripheral IRQ, ISR W1C and MRET.

This was run on GitHub Actions runners. Do not call it a local Windows Quartus/Questa simulation.

### 6.2 Previous exact-head baselines
- CI #618: 7/7 on SHA \`b2d82f0d47be677e6d66d90e6db2a6053200601e\`; verified standalone I2C, CPU integration, strict lint and reset cleanup before the later hardening tests.
- CI #615: 7/7 on SHA \`d059ee70e023c9c2bdc7f69eef05e8d2a9384d00\`; initial CPU/I2C sensor integration passed, before MMIO hardening.
- CI #622: failed I2C hardening test exposed a TXDATA dangling-else defect; preserve as defect history.
- CI #624: failed the BUSY-write assertion, helping isolate testbench synchronization and logic issues; preserve it as defect history.
- CI #626: corrected head passes all seven jobs and is the current verification baseline.

### 6.3 Core-level historical quantities
The earlier full-core baseline reports:
- 190,000 RV32I ALU stress results.
- 100,000 RV32M full-core results.
- 10,000 random decoder instruction words.
- 401,024 Booth signedness comparisons.
- 26,238 direct DUT/Sail instruction events and 2,058 EndOfTrace/reset-probe events from the earlier verified exact-head campaign.
These results are historical run-specific evidence. Do not silently carry them to a later head unless the corresponding CI job ran and passed on that exact head. The latest #626 Icarus job reruns the regression sequence; consult its artifact/log for per-step details.

## 7. Defects discovered and fixed

1. Initial I2C state flow released SCL/SDA after every byte; corrected by adding ACTIVE_IDLE bus ownership and returning byte completion there rather than releasing the bus.
2. TARGET register existed but was unused for address transmission; added explicit address-W and address-R commands 5 and 6.
3. Asynchronous SCL/SDA input sampling was hardened with two-flop synchronizers.
4. Disabled-controller and commands-before-START handling now report CMD_ERR rather than pretending a bus operation took place.
5. Strict Verilator found 32-bit shift/data leftovers and unused high RX bits; internal TX/RX registers are now eight bits and MMIO reads zero-extend.
6. Reset signal use in RAM write qualification caused a SYNCASYNCNET warning; RAM write reset release is separated from the core asynchronous reset net.
7. A testbench BFM drive signal needed net semantics (wire), not a procedurally initialized variable.
8. A nested TXDATA conditional had a dangling else. Explicit begin/end blocks now distinguish BUSY rejection from ignored unselected byte lanes.
9. The BUSY-write test was synchronized to a specific FSM bit-cell so the assertion occurs during a known in-flight byte.
10. I2C VCD files were moved to \`build/\` so CI artifacts actually include the waveforms.

Keep failures and fixes in the audit trail. Do not delete the failing workflow records.

## 8. Project source files and source authority

Current code/source-of-truth:
- GitHub repository branch and exact SHA above.
- ISA source: \`docs/INSTRUCTION_MATRIX_53.csv\`.
- Validation source: \`docs/VALIDATION_TEST_MATRIX.csv\`.
- Architecture: \`docs/ARCHITECTURE_AND_INTERFACE.md\`.
- Current implementation status: \`docs/IMPLEMENTATION_STATUS.md\`.
- Detailed I2C interface: \`docs/I2C_MMIO_INTERFACE.md\`.
- This handoff: \`docs/PROJECT_HANDOFF_2026-12-08.md\`.

A user-supplied file named \`مشروعي.pdf\` was directly inspected in this session. It is a 19-page academic 16-bit assembler assignment/report (four-hex-digit instruction style with operations such as MUL, DIV, AND, OR, XOR, BRZ, BRN, JMP, HLT, NOT), not a RISC-V RV32IM/I2C specification. Preserve it in the historical source archive, but do not let it override the approved RV32IM project form.

Other older files referenced in the earlier project conversation — \`معادلة التحكم.docx\`, \`الميكرو44444ابروشننPlan.pdf\`, and \`RISCV_CARD.pdf\` — were not accessible through the current Library retrieval path at the time of this handoff. Their contents must be reopened from the user's actual sources before making claims about them. A filename or prior summary is not a substitute for reading them.

## 9. Current limitations / non-claims

- No physical I2C sensor was used; sensor data came from a simulation BFM.
- No FPGA board or exact FPGA device is selected.
- No board-specific I/O wrapper, pin assignments, I/O standard, external pull-up sizing, level shifting, clock constraint, or reset-pin integration has been verified.
- No Quartus Analysis & Synthesis, Fitter, TimeQuest, device utilization, Fmax, .sof generation or board programming is claimed.
- No full-core formal equivalence proof, full multiplier equivalence proof, official RISC-V ACT certification, or upstream TestRIG vengine run is claimed.
- MISA is a zero-valued read view; FENCE is excluded; selected RV32I is not the complete standard profile.
- Divider remains combinational and may dominate critical path.
- I2C v1 excludes multi-controller arbitration, 10-bit addressing, bus-clear, FIFO/DMA, slave mode, SMBus PEC and Fast-mode physical timing validation.
- The MMIO interface is intentionally zero-wait/combinational-read. No wait/ready protocol exists.

## 10. Next work — required core deliverables and optional FPGA extension

### Gate A — document and repository closure
- Synchronize README, implementation status, architecture notes, project library docs, validation matrix and artifacts with exact SHA #626.
- Preserve defect history and older-source classification.
- Ensure project-library guard passes with synchronized 53-row ISA and updated validation matrix.

### Gate B — deeper I2C robustness
- Add assertions/formal safety properties for FSM state reachability, SCL/SDA open-drain behavior, no spurious STOP between bytes, command acceptance only when legal, and timeout exit.
- Consider coverage for write NACK followed by software STOP, repeated START after a byte, repeated read/ACK sequencing, and error clearing ordering.
- Consider tests for writes to every reserved byte lane and byte-strobe combinations.
- Review whether sticky error clear and new error same-cycle priority are documented and intentional.
- Add bus recovery (if required by project rubric) as a defined protocol feature, not a testbench-only behavior.

### Gate C — standards / physical interface
- Confirm a specific 7-bit sensor model and its datasheet, register map, power, bus voltage, pull-ups, clock limits and startup sequence.
- Define physical bidirectional I/O cells: drive 0 or high-Z only; never drive a strong high on SCL/SDA.
- Determine board pull-ups, external pull-up resistance/capacitance, level shifting, and reset wiring.
- Run real bus tests with logic analyzer/oscilloscope.

### Optional Gate D — FPGA mapping and timing (not mandatory under the official form)
- Only if the team chooses the optional prototype: select an exact FPGA board and part number; do not assume DE10-Lite/DE0-Nano until verified and available.
- Optional only: build device-specific QSF with actual pins, I/O standards and clock.
- Optional only: run Quartus Analysis & Synthesis, Fitter and TimeQuest.
- Inspect asynchronous memory mapping, logic cell count, worst path, slack, I2C pad timing, CDC and reset.
- Optional only: generate .sof and program the physical board.

### Gate E — required project validation package
- Build and run a bare-metal C program using the RV32IM RISC-V GCC toolchain; the current generated instruction demo is not a substitute.
- Implement and verify UART debugging/data transfer.
- Define and implement the required PC control interface.
- Complete RV32I base coverage, including FENCE, and update the synchronized instruction matrix.
- Archive testbench logs and VCD waveforms for the CPU, machine interrupts, I²C and UART/PC interfaces.
- Finalize the Arabic/English report against the official requirement matrix.

### Optional hardware prototype package
- Only if the team elects the optional FPGA prototype: collect Quartus reports, project files, bitstream hash, board photos, physical sensor results and measured bus waveforms.
- Absence of these hardware artifacts does not block the core project acceptance under the approved form.

## 11. Reproducibility / commands

The authoritative CI workflow is \`.github/workflows/rtl-simulation.yml\`. The important tests run on Ubuntu GitHub Actions. Typical commands (after installing tools):
\`\`\`bash
python3 scripts/check_instruction_matrix.py
python3 scripts/check_risc_library.py
iverilog -g2012 -Wall -s tb_i2c_master_mmio -o build/i2c_mmio_sim rtl/i2c_master_mmio.sv tb/tb_i2c_master_mmio.sv
vvp build/i2c_mmio_sim
iverilog -g2012 -Wall -s tb_rv32_mmio_i2c_demo_top -o build/rv32_mmio_i2c_sim rtl/rv32m_booth_radix4.sv rtl/rv32im_zicsr_singlecycle_core.sv rtl/i2c_master_mmio.sv rtl/rv32_mmio_i2c_demo_top.sv tb/tb_rv32_mmio_i2c_demo_top.sv
vvp build/rv32_mmio_i2c_sim
python3 scripts/make_i2c_mmio_demo.py
\`\`\`
The firmware generator rewrites its output file. CI checks that the regenerated HEX matches the committed image. Run from repository root.

## 12. New-session instruction

Start from this handoff and inspect the exact branch/head/CI links above. Then read \`docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md\`, \`docs/IMPLEMENTATION_STATUS.md\`, \`docs/ARCHITECTURE_AND_INTERFACE.md\`, \`docs/I2C_MMIO_INTERFACE.md\`, and \`docs/VALIDATION_TEST_MATRIX.csv\`. Do not ask the user to re-confirm already established project scope or repository permission. Do not declare local Quartus/board success from GitHub CI. Continue with Gate A, then Gate B; do not merge any Draft PR automatically.


## Appendix A — source-based standards notes

NXP UM10204 Rev.7 describes a seven-bit target address followed by the R/W direction bit. It classifies arbitration and clock synchronization as not applicable in a single-controller configuration; clock stretching is optional for single-controller configurations. The current v1 implementation supports clock stretching but intentionally does not claim multi-controller arbitration. Reference: https://community.nxp.com/pwmxy87654/attachments/pwmxy87654/other/18306/1/UM10204_I2CSpec.pdf?inline=true

OpenTitan's documented I2C controller uses a more extensive design with FIFO paths and differentiated interrupt causes. It is a reference for future architecture review, not a compatibility claim: https://opentitan.org/book/hw/ip/i2c/index.html

The official RISC-V Ratified Specifications Library lists v20260120 for the Unprivileged and Privileged ISA libraries at the time of the documentation update: https://docs.riscv.org/
