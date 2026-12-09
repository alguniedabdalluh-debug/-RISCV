# I2C MMIO controller — interface, timing, integration and limits
Date: 2026-12-08  
Base implementation branch: `feature/mmio-i2c-controller` @ `4cad0633ea20a1fdc9f2eab4bcb1e8b1174295c7`  
Hardening candidate: `audit/engineering-audit-2026-12-08` @ `4a1315b6e971838289a1d282456fe4ad5accf5f4`  
PR #17 CI: [#700 — PASS 7/7](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971177199)
Documentation synchronization for the earlier snapshot was then verified by [CI #701 — 7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971708245) on head `803fe1ef42c3f422219e9619517edf2aa17ab82f`. The latest audited repository checkpoint is CI #712 on `285795d3a08d552b491615224ece41e24faffa61`; see the current handoff for the updated combined I²C/UART top.

> The divider/ROM/timeout hardening is tested on the PR merge candidate and remains in Draft PR #17. It is not yet merged into the base branch or `main`.


## 1. What this implementation is

This is a single-controller, 7-bit-address I2C master peripheral attached to the existing single-cycle RV32 core through the core's combinational data-memory read and synchronous byte-strobe write interface. It does not add a wait state to the core. The CPU reads and writes MMIO registers in the normal single-cycle memory phase; an independent peripheral FSM then performs the serial I2C transaction over SCL/SDA.

Files:
- \`rtl/i2c_master_mmio.sv\`: synthesizable MMIO I2C master.
- \`rtl/rv32_mmio_i2c_demo_top.sv\`: board-neutral CPU + instruction ROM + local RAM + MMIO decode + I2C + IRQ aggregation wrapper.
- \`tb/tb_i2c_master_mmio.sv\`: standalone I2C bus BFM and protocol regression.
- \`tb/tb_rv32_mmio_i2c_demo_top.sv\`: CPU firmware + stateful sensor-register BFM + interrupt integration regression.
- \`firmware/i2c_mmio_demo.hex\`: generated 66-word (66 instructions) firmware image.
- \`firmware/i2c_mmio_demo.S.md\`: human-readable firmware listing and expected bus transaction.
- \`scripts/make_i2c_mmio_demo.py\`: deterministic, small explicit instruction encoder for this demonstration only; it is not a general RISC-V assembler.

The I²C peripheral integration itself preserves the CPU core's single-cycle data-port timing contract. The current ISA matrix is 54 entries (40 RV32I including FENCE, eight RV32M, six Zicsr); MRET remains additional and outside the matrix count. FENCE.I is not supported. The 53-entry/39-RV32I wording in earlier reports describes a superseded pre-FENCE snapshot.

## 2. MMIO address map

The wrapper decodes the I2C peripheral at \`0x40000000\` through \`0x40000020\`, inclusive, on word-aligned accesses. The local data RAM is separately mapped at \`0x80000000\` for 64 words (256 bytes) in this demonstration wrapper.

| Absolute address | Offset | Register | Access | Implemented meaning |
|---|---:|---|---|---|
| 0x40000000 | 0x00 | CTRL | R/W | bit 0 ENABLE; other bits read zero |
| 0x40000004 | 0x04 | STATUS | R/W1C | bit 0 BUSY, 1 DONE, 2 NACK, 3 TIMEOUT, 4 CMD_ERR, 5 BUS_ACTIVE |
| 0x40000008 | 0x08 | TXDATA | R/W | low byte is transmitted; byte lane 0 is the valid write lane |
| 0x4000000C | 0x0C | RXDATA | R | last received byte in bits [7:0], upper bits zero |
| 0x40000010 | 0x10 | CLKDIV | R/W | bits [15:0], must be non-zero; updated only with bus idle |
| 0x40000014 | 0x14 | TARGET | R/W | seven-bit target address in bits [6:0]; updated only with bus idle |
| 0x40000018 | 0x18 | CMD | R/W | bits [2:0] command; bit 8 controls ACK/NACK after READ |
| 0x4000001C | 0x1C | IRQ_EN | R/W | bits [3:0] enable DONE, NACK, TIMEOUT, CMD_ERR |
| 0x40000020 | 0x20 | IRQ_STATUS | R/W1C | bit 0 live IRQ, bits 1..4 sticky cause views |

W1C writes use byte lane 0. In STATUS/IRQ_STATUS, writing one to bit 1 clears DONE, bit 2 clears NACK, bit 3 clears TIMEOUT, and bit 4 clears CMD_ERR. The live IRQ bit is read-only. The IRQ output is the OR of enabled sticky causes:
- DONE: IRQ_EN[0]
- NACK: IRQ_EN[1]
- TIMEOUT: IRQ_EN[2]
- CMD_ERR: IRQ_EN[3]

Reserved bits are masked on readback. TXDATA and RXDATA are implemented as eight-bit internal registers; the 32-bit MMIO read bus zero-extends them.

## 3. Command encoding and bus ownership

Write CMD with byte lane 0 selected:
- \`1\`: START when bus inactive; repeated START when bus already active.
- \`2\`: STOP. Rejected if there is no active transaction.
- \`3\`: transmit TXDATA. Requires an active transaction.
- \`4\`: receive one byte. Requires an active transaction. CMD[8]=1 drives ACK; CMD[8]=0 releases SDA for NACK.
- \`5\`: transmit the programmed seven-bit TARGET followed by W=0.
- \`6\`: transmit TARGET followed by R=1.

After START completes, the controller owns the bus and enters ACTIVE_IDLE: SCL is held low and SDA is released. Completing a WRITE or READ byte returns to ACTIVE_IDLE, not to a released-bus state. This is necessary to support sequential bytes and repeated START without an unintended STOP. STOP is the operation that releases both open-drain lines and clears BUS_ACTIVE.

The target-address commands are explicit. For target 0x50, command 5 transmits address byte 0xA0; command 6 transmits 0xA1.

Commands that need an active transaction are rejected before START. A second command cannot pre-empt an in-flight byte. TXDATA writes while BUSY are rejected and set CMD_ERR; writing a non-selected byte lane is ignored. CTRL, CLKDIV and TARGET configuration is locked while a transaction is active. CLKDIV=0 is rejected and the previous non-zero divider is retained.

NACK is recorded as sticky status; software chooses whether/how to end the transaction. The controller does not silently claim that a NACK has completed the whole bus transaction.

## 4. Electrical and clocking model

SCL and SDA are open-drain control interfaces:
- \`scl_drive_low=1\` means the controller pulls SCL low; 0 means release (high impedance at the physical pad).
- \`sda_drive_low=1\` means the controller pulls SDA low; 0 means release.
- \`scl_in\` and \`sda_in\` are the resolved physical bus levels fed back to the controller.

The RTL does not drive a logic one onto either line. A board-specific wrapper must instantiate or infer appropriate bidirectional I/O behavior, connect pull-ups, confirm I/O voltage compatibility with the sensor, and connect the resolved pad level back to scl_in/sda_in. The testbenches model pull-ups with \`tri1\`; this is an ideal digital model, not an analog rise-time simulation.

SCL/SDA inputs pass through two-flop synchronizers before FSM sampling. Clock stretching is supported by releasing SCL and waiting for the synchronized input to become high, with a bounded TIMEOUT_CYCLES limit.

The reset-loaded divider uses ceiling division:

`HALF_PERIOD_CYCLES = ceil(CLK_HZ / (2 * I2C_HZ))`
`DEFAULT_CLKDIV = max(1, HALF_PERIOD_CYCLES - 1)`

The FSM counts while `divider_count < clkdiv_reg`, so each SCL half-period is `CLKDIV + 1` system-clock cycles. Ceiling division is intentional: floor division can make the generated SCL frequency exceed the requested I2C_HZ when the ideal half-period is non-integral. The divider is symmetric for low and high phases; clock stretching extends the high phase when the target holds SCL low.
The configured demonstration uses:
- system clock: 50 MHz
- I2C rate target: 100 kHz Standard-mode
- half-period divider: 249 (250 system-clock periods per half-cycle)
- nominal SCL low/high phases: 5 microseconds each, excluding synchronization/transition overhead.

CLKDIV is a single symmetric divider. It does not expose independently programmable tLOW/tHIGH values. The v1 profile is intended for single-controller Standard-mode at 100 kHz; do not infer Fast-mode timing compliance or electrical timing closure from RTL simulation alone.

## 5. CPU + sensor integration demonstration

The firmware:
1. Sets mtvec to 0x800000F0, enables MEIE and global MIE.
2. Enables the I2C controller, programs divider 249 and TARGET=0x50.
3. Issues START and address-W (0xA0).
4. Writes register pointer 0x02.
5. Issues repeated START and address-R (0xA1).
6. Reads one byte and NACKs the final byte.
7. Reads RXDATA into x5 and issues STOP.
8. Enables DONE interrupt after the polled transaction.
9. Enters a main self-loop. The ISR W1C-clears DONE, allows the two-flop core interrupt synchronizer to observe deassertion, then executes MRET.

The stateful simulation sensor model has register 0x02 = 0x5A. The CPU integration test verifies:
- x5 == 0x0000005A
- mcause == 0x8000000B (machine external interrupt)
- global MIE restored after MRET
- synchronized core IRQ and peripheral IRQ deasserted after W1C
- exactly one trap observed
- bus inactive and SCL/SDA released after STOP.

This is a simulation BFM. It is not an actual sensor driver tested against a physical I2C component.

## 6. Verification evidence — exact head

GitHub Actions run #626 completed 7/7 successfully on exact head:
\`7bba5171672f4875fdb07d5ea5f517ccdcbff67a\`.

Run URL: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47941355536

All seven jobs passed:
1. Icarus simulation
2. Verilator strict lint
3. FPGA compact demo system
4. Formal Booth CSA invariant
5. Direct DUT/Sail DII tandem
6. Yosys structural check
7. Sail RVFI-DII trace reference

The exact Icarus log contains:
- \`PASS I2C MMIO master: masks/strobes, START/repeated START/STOP, 7-bit address W/R, byte scoreboard, 16 seeded writes, ACK/NACK, clock stretching, timeout, IRQ W1C and mid-byte reset\`
- Seed: \`C0FFEE17\`, 16 pseudo-random payload bytes compared by the target BFM.
- Active-byte timeout regression: SCL is stretched during an in-flight address byte; the controller must abort, release its drive-low outputs, clear BUS_ACTIVE, latch TIMEOUT/DONE, and permit a fresh START/STOP after the target releases SCL.
- Default-divider arithmetic regression: 50 MHz/400 kHz yields divider 62, 50 MHz/100 kHz yields 249, and 1 MHz/100 kHz yields 4.
- \`Wrote 66 instructions\` from the deterministic firmware generator.
- \`PASS RV32 MMIO/I2C integration: CPU firmware, 7-bit sensor address, register pointer, repeated START, RXDATA, peripheral IRQ, ISR W1C and MRET\`.

This establishes bounded digital simulation, lint and generic structural checks on this SHA. It is not exhaustive formal proof of the I2C FSM, a full-core formal proof, a vendor Quartus fit, or physical hardware validation.

## 6A. Additional timing and timeout hardening (2026-12-08)

The default divider now uses ceiling division to prevent overspeed for non-integral clock ratios. The integration wrapper also declares the number of initialized firmware words separately from ROM capacity; the 66-word demonstration image is loaded into the first 66 words of its 128-word ROM, whose remaining words stay NOP-filled. This removes the non-fatal short-image readmemh warning without shrinking the address aperture.

The standalone I2C regression now covers timeout while a transaction is active, not only a stuck bus before START. It checks output release, sticky status/IRQ, W1C clearing, and successful START/STOP recovery after SCL is released. A dedicated divider regression covers exact and non-integral clock ratios.

## 7. Defect history retained for audit

Two specific test-development defects were found and corrected before the passing exact-head run:
- The sensor BFM output was declared as a variable where the testbench required a driven net. It was changed to a wire; the Icarus integration test then elaborated and ran.
- A nested TXDATA conditional had a dangling \`else\`. The \`else\` bound to the inner byte-lane condition rather than the outer BUSY test, so BUSY writes failed to raise CMD_ERR and unselected lanes could be mishandled. Explicit begin/end blocks corrected this. The regression now checks both that BUSY writes set CMD_ERR and preserve TXDATA, and that an unselected lane is ignored without generating CMD_ERR.

An earlier stress CI exposed these defects; CI #626 subsequently passed on the corrected head. Keep the failing-run evidence in the audit archive rather than deleting the failure history.

## 8. Explicit v1 limitations

Not implemented or not physically verified:
- multi-controller arbitration and arbitration-lost recovery
- multi-controller clock synchronization
- ten-bit addressing
- bus-clear/recovery clock pulses following stuck-bus timeout
- I2C slave mode
- FIFO/DMA/interrupt queueing or multi-byte burst buffer
- SMBus PEC, SMBus alert, high-speed mode
- independent low/high timing registers or Fast-mode timing characterization
- actual sensor part-specific power-up/configuration sequence
- analog rise/fall-time, capacitance, pull-up resistor sizing or signal-integrity verification
- board-specific bidirectional pad wrapper, pin constraints, I/O standards and level-shifting decision
- Quartus Analysis & Synthesis, Fitter, TimeQuest timing closure, SOF generation, or physical board test.

## 9. Next engineering gates

1. Complete the MMIO/I2C register and protocol review, including the remaining formal/assertion strategy for FSM safety and timeout recovery.
2. Select the actual FPGA board/device and sensor; check voltage, pull-ups, pins, and clock.
3. Add the board-specific I/O wrapper and pin/clock constraints without guessing.
4. Run Quartus Analysis & Synthesis, Fitter and TimeQuest on the exact device; inspect resource use and worst-path timing.
5. Program the FPGA and capture SCL/SDA waveforms using a logic analyzer/oscilloscope with a real sensor.
6. Record hardware test evidence, reset recovery, NACK, stretching, and interrupt behavior.
7. Only then mark the I2C sensor-interface project physically demonstrated.

## 10. Interface compatibility decision

The existing CPU memory interface has no wait/ready/stall signal. The peripheral therefore presents combinational read data for its MMIO register bank and accepts writes at the normal active edge. The multi-millisecond bus operation is performed by the I2C FSM after a command write, while the CPU polls STATUS or responds to the level interrupt. This is an intentional interface decision; do not add a blocking bus wait to the current single-cycle core. If future MMIO devices need variable-latency data responses, define a new bus protocol/core interface rather than silently stretching this port.


## 11. External technical references

- [NXP UM10204 I2C-bus specification and user manual, Rev. 7.0 (1 October 2021)](https://community.nxp.com/pwmxy87654/attachments/pwmxy87654/other/18306/1/UM10204_I2CSpec.pdf?inline=true). It defines START/STOP, seven-bit address plus R/W bit, wired-AND/open-drain operation, and the applicability of arbitration/synchronization versus clock stretching. In a single-controller configuration, arbitration and multi-controller clock synchronization are not applicable; clock stretching is optional. The present implementation supports stretching but does not implement multi-controller arbitration.
- [OpenTitan I2C IP documentation](https://opentitan.org/book/hw/ip/i2c/index.html). Used as a comparative architecture reference for richer FIFO-based operation and differentiated interrupt causes. It is not an implementation target and no compatibility claim is made.
- [RISC-V Ratified Specifications Library](https://docs.riscv.org/). At the time of this update, the official site lists v20260120 for the unprivileged and privileged ISA libraries. The project continues to pin the documented selected RV32I/M/Zicsr and Machine ISA baseline; the I2C peripheral does not change the instruction matrix.


## 12. Later UART top-level integration (8 December 2026)

A separate UART MMIO peripheral was subsequently added to `rv32_mmio_i2c_demo_top.sv` at `0x40000100..0x40000114`. The wrapper combines external, I²C and UART interrupt levels before the core interrupt synchronizer. UART unit verification and top-level elaboration pass in CI #712, but the system-level I²C test holds UART RX idle; CPU firmware-driven UART transactions/ISR and PC-host communication are still open. See [UART MMIO interface](UART_MMIO_INTERFACE.md) and [current implementation status](IMPLEMENTATION_STATUS.md).


## 13. SDA release qualification for START and STOP (9 December 2026)

The controller now requires synchronized SCL=HIGH and SDA=HIGH before it completes a fresh START or repeated START. It also waits for SDA=HIGH in `ST_STOP_RELEASE` before it reports a successful STOP and drops bus ownership. If the target holds SDA LOW, the existing bounded timeout path reports TIMEOUT/DONE, clears BUS_ACTIVE, and does not report a false START/STOP edge.

`tb/tb_i2c_master_mmio.sv` adds two directed regressions: SDA held LOW during repeated START, and SDA held LOW during STOP release. Each verifies timeout without a spurious edge and a subsequent fresh-START recovery after the external line is released. The I2C standalone regression and divider check passed on exact source head `1dd93ec0b6d50e4329453fed2dd619f71858cd0a`, CI #799 (run `48380081112`, all seven jobs PASS). Its Icarus log contains `PASS I2C MMIO master` and `PASS I2C default divider`; the full PC-control sensor BFM test also prints `PASS PC CONTROL`.

This is digital BFM evidence only. Bus-clear clock pulses for a permanently stuck SDA line remain outside v1; the controller times out and releases its own drive-low outputs but does not attempt nine recovery clocks. No physical sensor or electrical timing claim is made.


## 14. Exact-head I²C revalidation — CI #800 (9 December 2026)

The full [CI #800 run](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48382234441) passed 7/7 on exact tested head `98a3fa941a988ce31aee968a8a981aa656556552`. Icarus re-executed the standalone I²C protocol regression, the default-divider rounding check, CPU/sensor-BFM IRQ integration, and the GCC C I²C sensor/DONE ISR/MRET test. The protocol log marker covers START/repeated START/STOP, seven-bit address W/R, ACK/NACK, 16 seeded writes, clock stretching, idle and active timeout recovery, IRQ W1C and mid-byte reset. The held-SDA repeated-START and STOP-release checks also passed on this exact head.

The C I²C test read model value 0x5A and emitted the expected 15 UART bytes after DONE/W1C/MRET. Evidence remains behavioral sensor BFM only; no physical sensor/electrical test is claimed. Full Icarus log artifact `16325765932`; GCC I²C evidence artifact `16325440844`.
