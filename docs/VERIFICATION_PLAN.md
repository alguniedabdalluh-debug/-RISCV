# Verification plan — RV32IM graduation project
**Current baseline:** 8 December 2026  
**Current instruction matrix:** 54 entries = 40 RV32I (including FENCE) + 8 RV32M + 6 Zicsr; MRET outside the count. FENCE.I unsupported.

## 1. Verified baseline

The latest RTL checkpoint is SHA `285795d3a08d552b491615224ece41e24faffa61` on `audit/engineering-audit-2026-12-08`. GitHub Actions [CI #712](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47983125982) completed all seven jobs successfully: Icarus, Verilator lint, Yosys structural, DII tandem, FPGA demo RTL, formal CSA invariant and Sail RVFI-DII.

Icarus exact PASS lines cover FENCE, UART standalone peripheral, and CPU/MMIO/I²C/Sensor BFM/interrupt/MRET integration. See `docs/VALIDATION_TEST_MATRIX.csv` for row-level evidence and `docs/PROJECT_HANDOFF_2026-12-08.md` for exact SHA/limitations.

## 2. Current verification coverage

- Directed and bounded random RV32I R/I ALU, loads/stores, lanes, branch conditions, jumps and U-type operations.
- RV32M multiplication/division/remainder including arithmetic corner cases and stress comparisons.
- Zicsr operation, write intent, CSR permissions, identification CSRs, counters and MIP behavior.
- Synchronous traps, misalignment/access faults, machine interrupt masking, trap stacking, MRET, and external MEIP.
- FENCE: ordering point, FENCE.TSO, reserved fm/pred/succ, ignored rs1/rd, no side effects; FENCE.I illegal.
- I²C standalone protocol tests and CPU integration with stateful sensor BFM, IRQ/W1C/MRET.
- UART standalone TX/RX 8N1, minimum baud divider, malformed-frame recovery, overrun/errors, IRQ/W1C.
- Generic structural/lint checks and bounded Sail/DII comparisons.

## 3. Mandatory remaining tests — ordered

### A. CPU-to-UART MMIO path
Create a compact firmware image or small encoder-backed test program which:
1. programs BAUD_DIV, CTRL and IRQ_EN via CPU stores;
2. transmits a known byte by writing DATA;
3. checks TX_BUSY/TX_READY/TX_DONE via CPU loads;
4. receives a byte driven by a serial BFM into uart_rx;
5. polls RX_VALID, reads DATA, compares expected payload and verifies read-to-clear;
6. enables RX/TX_DONE/error interrupts, enters Machine ISR, examines UART IRQ_STATUS, clears W1C causes and returns with MRET;
7. proves no unwanted retrap or lost byte.
The current top-level idle hookup is not sufficient for this test.

### B. Simultaneous IRQ source behavior
Assert external IRQ, I²C IRQ and UART IRQ concurrently and in different orders. Confirm how the ISR identifies the source, clears each cause, handles deassertion through the two-flop core synchronizer, avoids immediate MRET retrap, and does not starve a pending second cause. The top supplies a combined OR level; do not assume distinct vectored inputs.

### C. PC control interface
Ask supervisor to clarify what “PC control interface” specifically means in the graduation form. UART is a plausible physical transport, but neither transport semantics nor a packet protocol is approved yet. After agreement, define command set, framing, register/sensor access model, response/error codes, timeout/retry and integrity check, then build PC host client and end-to-end BFM tests. Label any early design proposal as proposed, not requirement.

### D. RISC-V GCC bare-metal C application
Install/provision an ELF toolchain; verify compiler supports `-march=rv32im` and the required CSR extension option if used. Use `-mabi=ilp32`, define linker memory regions and reset entry, startup, stack, data/BSS and trap/interrupt entry. Compile a real C application (sensor read + UART output is an appropriate target), inspect objdump, convert ELF/section data to instruction-memory HEX, load into simulation and verify UART/I²C transactions and memory/CSR outcomes. Existing 66-word I²C image is not a GCC C program.

### E. Waveform and artifact catalogue
For each key accepted requirement, record testbench, source list, parameters, compile/run command, VCD location, signals to inspect, pass criterion, log line, SHA and CI URL. Include CPU fetch/retire, trap, external IRQ, I²C bus, UART TX/RX, malformed frame recovery and simultaneous IRQ waveforms.

## 4. Optional FPGA validation gate

This path is optional under the registration form and hardware availability. Only if selected:
- choose exact board/part and confirm budget/shipping;
- resolve asynchronous memory read vs synchronous M9K (or change memory/core contract through approved ADR);
- set clock/reset/pins/IO standards and open-drain pad/pull-up/voltage interface;
- run Quartus Analysis & Synthesis, Fitter, TimeQuest;
- archive resource, warnings, critical path/slack/Fmax, SOF and board tests.
Yosys generic structure is not Quartus fitting evidence.

## 5. Formal/reference verification limits

- `formal-csa-invariant` verifies only sum preservation of the Booth CSA compressor tree modulo its width.
- Sail/DII verifies only the supplied bounded instruction traces.
- Directed/random simulation is not exhaustive.
- No ACT certification or full-core formal proof is claimed.

## 6. CI release discipline

Every code/document guard change must be checked on the exact resulting commit SHA. Read job logs; do not infer PASS details from green badge alone. Keep failures and explain fixes. No PR merge or `main` state may be claimed unless GitHub confirms it.

## 7. CPU-driven UART polling integration

The standalone UART unit regression is now complemented by `tb/tb_cpu_uart_mmio.sv`, which executes a deterministic 26-instruction RV32I image on the production CPU/top. CPU firmware configures BAUD_DIV/CTRL, transmits 0xA5, polls TX_DONE, receives 0x3C from a cycle-accurate host BFM, polls RX_VALID, reads DATA, validates read-to-clear and stores a PASS marker in RAM. The script regenerates the instruction image and checks the branch targets before CI runs the test.

Initial implementation status: pending exact-head CI. UART Machine-mode ISR and simultaneous source behavior remain separate gaps.
