# UART MMIO Peripheral — Interface and Verification Specification
**Status date:** 11 December 2026  
**RTL:** `rtl/uart_mmio.sv`  
**Unit test:** `tb/tb_uart_mmio.sv`  
**Top integration:** `rtl/rv32_mmio_i2c_demo_top.sv`  
**Latest full-system checkpoint:** CI #876, tested SHA `31a9644c49ca0c24abbd63ba56a93abfb44eae26` (run `48741680206`, 9/9 PASS).

## 1. Scope and verified boundary

The UART is a synthesizable, memory-mapped, full-duplex serial peripheral with 8N1 framing. It is now instantiated in the board-neutral RV32 top and its interrupt output is combined with external and I²C interrupt levels. The standalone UART testbench passes on CI #712.

Important distinction: the unit-level UART function and RTL top-level hookup are verified. In addition, `tb_cpu_uart_mmio.sv` runs the production core and top-level decoder, configures UART through CPU MMIO, transmits `0xA5`, receives `0x3C` from a host BFM, reads DATA to clear RX_VALID, and stores PASS in RAM. This polling integration passed CI #719/#735. CI #747 additionally passed UART RX Machine-mode ISR service while external IRQ and I²C DONE were simultaneously pending. TX_DONE/error ISR cases and the PC-host protocol/client remain open.

## 2. Top-level pins and address decode

Top-level ports:
- `uart_rx`: asynchronous serial input; idle level is high.
- `uart_tx`: serial output; idle level is high.
- `uart_irq_debug`: visibility of the UART peripheral's interrupt level.

UART address window:
- Base address: `0x40000100`
- Last mapped register: `0x40000114`
- Decode: aligned words at offsets `0x00, 0x04, 0x08, 0x0C, 0x10, 0x14`.

The demo top routes UART reads into the CPU data read mux, writes through the existing data-memory write interface and byte strobes, includes UART in data access-fault decode, and instantiates `uart_mmio`. The composed interrupt is:

```systemverilog
assign core_irq = ext_irq | i2c_irq | uart_irq;
```

The core currently receives a combined level, not a per-source vector. Software must identify and clear pending peripheral causes by reading peripheral status/IRQ registers. The simultaneous-level regression in CI #747 verifies external/I²C/UART RX assertion together, independent peripheral clearing and no re-trap. The design remains a single OR-combined level input; it is not a per-source priority controller or event FIFO.

## 3. Register map

All offsets are word aligned. `mmio_wstrb[0]` selects the low byte. The implemented register fields are below.

| Offset | Address | Register | Access | Description |
|---|---|---|---|---|
| `0x00` | `0x40000100` | DATA | RW | Write low byte to launch TX; read low byte to obtain RX byte and clear RX_VALID |
| `0x04` | `0x40000104` | STATUS | RO | Status and sticky error flags |
| `0x08` | `0x40000108` | BAUD_DIV | RW | Number of system clock cycles per serial bit |
| `0x0C` | `0x4000010C` | CTRL | RW | Bit 0 TX enable, bit 1 RX enable |
| `0x10` | `0x40000110` | IRQ_EN | RW | Bit 0 RX event, bit 1 TX_DONE, bit 2 error summary |
| `0x14` | `0x40000114` | IRQ_STATUS | RO/W1C | Bit 0 is live RX_VALID; sticky bits 1..5 are cleared by writing one |

### STATUS bit fields

| Bit | Name | Meaning |
|---:|---|---|
| 0 | TX_BUSY | TX FSM currently transmitting |
| 1 | TX_READY | `!TX_BUSY` |
| 2 | RX_VALID | One received byte is available |
| 3 | RX_OVERRUN | A new byte arrived before the unread byte was consumed |
| 4 | FRAME_ERR | Stop-bit/framing error detected |
| 5 | TX_DONE | Sticky completed-transmit event |
| 6 | CONFIG_ERR | Invalid or disallowed register configuration/write detected |
| 7 | TX_OVERRUN | A DATA write was attempted while TX was busy |

### IRQ_STATUS bit fields

| Bit | Cause | Clear rule |
|---:|---|---|
| 0 | RX_VALID | Cleared by reading DATA; level indication, not W1C |
| 1 | TX_DONE | W1C |
| 2 | RX_OVERRUN | W1C |
| 3 | FRAME_ERR | W1C |
| 4 | CONFIG_ERR | W1C |
| 5 | TX_OVERRUN | W1C |

The interrupt output is asserted when an enabled cause is active:
- RX_VALID and IRQ_EN[0];
- TX_DONE and IRQ_EN[1];
- any of RX_OVERRUN, FRAME_ERR, CONFIG_ERR or TX_OVERRUN and IRQ_EN[2].

The RX byte register is one byte deep. An overrun preserves the unread byte rather than silently replacing it; software must read DATA to release RX_VALID. There is no FIFO.

## 4. Serial format and baud divider

- Frame: 1 start bit (low), 8 data bits, no parity, 1 stop bit (high).
- Data order: least-significant bit first.
- TX/RX are full duplex and have independent state machines.
- RX input passes through a two-flop synchronizer.
- `BAUD_DIV` means system clock cycles per bit; minimum accepted value is 8. The register is 16-bit wide.
- BAUD_DIV updates are accepted only while TX is idle and the RX state machine is idle. An invalid value or write while configuration is locked sets CONFIG_ERR.
- Default top parameters: `CLK_HZ=50_000_000`, `BAUD_RATE=115_200`. Rounded default divider is 434 cycles/bit (50 MHz / 115200 ≈ 434.03).
- Reset default calculation is range-checked; fallback constant is 434 if the parameter-derived divider is outside the supported 8..65535 range.
- This implementation has no configurable parity, stop-bit count, RTS/CTS, software flow-control engine, DMA or FIFO.

Selected non-zero writes to reserved upper byte lanes [23:16] or [31:24] set CONFIG_ERR. Unselected lanes do not by themselves constitute a write to those reserved bytes.

## 5. Transaction semantics

### TX
1. Software enables TX in CTRL[0].
2. Software writes one byte to DATA with low byte strobe.
3. The peripheral drives start low, then eight data bits LSB-first, then stop high.
4. TX_BUSY remains asserted through the frame; TX_READY reflects not busy.
5. TX_DONE becomes sticky at completion and can request an interrupt if enabled.
6. A DATA write while busy is rejected and raises TX_OVERRUN. It does not replace the active shift byte.

### RX
1. Software enables RX in CTRL[1].
2. An asynchronous incoming frame is synchronized and checked.
3. A valid frame deposits one byte in RX_DATA and asserts RX_VALID.
4. Reading DATA returns that byte and clears RX_VALID.
5. If another valid byte arrives before software consumes the previous byte, RX_OVERRUN is set and the previous unread byte is retained.
6. A bad stop bit sets FRAME_ERR. RX_RECOVER waits for the synchronized line to return high before rearming start detection, preventing the tail of a malformed low frame from being interpreted as a phantom new start.

### Configuration / write lanes
- CTRL changes and BAUD_DIV changes are accepted only when serial engines are idle.
- DATA transmit uses byte lane 0.
- IRQ_EN uses low byte.
- IRQ_STATUS W1C uses low byte.
- Non-zero writes into selected reserved upper byte lanes set CONFIG_ERR.

## 6. Verification and regression evidence

The UART self-checking testbench `tb/tb_uart_mmio.sv` and Icarus job in CI #712 explicitly pass:
- TX and RX 8N1;
- LSB-first bit order;
- RX_DATA read-to-clear;
- RX overrun with retention of unread data;
- framing-error detection;
- short start-glitch rejection;
- TX busy write rejection and TX overrun status;
- BAUD_DIV validation;
- IRQ enable/IRQ_STATUS W1C behavior;
- minimum divider 8 receive test;
- malformed-frame recovery with no phantom RX_VALID.

The exact log line is:

`PASS UART MMIO: 8N1 TX/RX, LSB-first, RX read-to-clear, overrun, framing error, glitch rejection, TX busy rejection, BAUD validation and IRQ/W1C`

CI #712 completed all seven jobs on exact SHA `285795d3a08d552b491615224ece41e24faffa61`: Yosys structural check, Verilator lint, DII tandem reference, FPGA demo system, Icarus simulation, formal CSA invariant and Sail RVFI-DII reference.

### Historical defect and fix

CI #711 on the preceding UART top-integration candidate failed with `Minimum-divider RX mismatch: ff`. After a malformed frame, RX had returned directly to idle while the line was still low, so it re-detected the remainder of the bad frame as a new start. Commit `285795d3a08d552b491615224ece41e24faffa61` added RX_RECOVER, which waits for synchronized RX high before rearming. CI #712 re-ran the corrected test successfully. Preserve the failure and its resolution in the history.

## 7. Required next tests (not yet passed)

1. **PASS — CPU UART polling TX/RX:** real CPU MMIO configures CTRL/BAUD_DIV, transmits `0xA5`, receives `0x3C`, reads DATA, clears RX_VALID and writes a RAM PASS marker. Revalidated in CI #735.
2. **PASS — host BFM polling path:** cycle-accurate 8N1 stimulus/observation is integrated with the real top-level UART pins.
3. **OPEN — UART Machine-mode ISR:** CPU must accept RX/TX/error IRQ, identify UART source, service/clear it, execute MRET and avoid immediate re-trap.
4. **OPEN — interrupt causes via CPU:** TX_DONE IRQ, framing-error IRQ, overrun IRQ and error W1C must be checked through the CPU CSR/trap path.
5. **OPEN — simultaneous sources:** external, I²C and UART IRQ tests must verify source identification/clearing and no lost or starved event.
6. **OPEN — PC-host application:** only after the registration form's PC-interface meaning and protocol are confirmed.

Until those tests pass, report UART as **unit-tested and top-integrated**, not as a fully software-validated PC communication subsystem.

## 8. CPU-driven polling integration regression

A new full-system regression has been added in `tb/tb_cpu_uart_mmio.sv`. Unlike the standalone UART test, it runs an instruction image through the production single-cycle CPU and the real top-level MMIO decoder.

The generated 26-word RV32I firmware (`scripts/make_uart_mmio_demo.py`, `firmware/uart_mmio_demo.hex`) writes BAUD_DIV and CTRL, transmits byte `0xA5`, polls TX_DONE, receives a host-BFM byte `0x3C), polls RX_VALID, reads DATA and checks read-to-clear, compares the received byte, then records the result in data RAM. The BFM samples the actual top-level TX pin and drives the RX pin with 8N1 timing.

The test also checks UART configuration, CPU registers, sticky error flags, IRQ inactivity while IRQ_EN is zero, and absence of unexpected traps. Reproduction commands and the VCD signal list are in `docs/CPU_UART_INTEGRATION.md`.

**Verified status:** CPU-driven polling integration PASS in CI #719 and exact-head CI #735. It does not cover Machine-mode UART ISR or simultaneous interrupt sources.


## 9. Latest exact-head system integration evidence — CI #735

Run [48007225836](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48007225836) passed 7/7 jobs on exact PR head `b885156d42ad8f397b3326707949beabf37e46b0`. Icarus revalidated CPU-driven UART polling TX/RX; `IRQ_EN=0`, so this is not UART ISR evidence. The CPU/I²C sensor-BFM/IRQ/W1C/MRET integration also passed. The combined top-level interrupt remains a single signal `ext_irq | i2c_irq | uart_irq`; multi-source arbitration is not yet proven.


## 10. CPU RX ISR and concurrent-source verification — CI #747

On tested code head `003f9a0551d2962744909190cbbfcd57fc9661d0`, [CI #747](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48012221992) passed all seven workflow jobs. The Icarus system test `tb_irq_source_concurrency.sv` enabled UART RX IRQ, held I²C DONE sticky and external IRQ asserted, and delayed global MIE until all three sources were pending. The one Machine ISR:
- W1C-clears I²C `IRQ_STATUS` DONE;
- reads UART STATUS and observes `RX_VALID=1`;
- reads DATA to clear RX_VALID and stores received byte `0xC9`;
- executes MRET; and
- returns to interrupted PC without re-trap.

The test proves UART **RX ISR only** plus persistent simultaneous levels on the existing combined MEIP input. TX_DONE/error ISR cases, short external pulses/event FIFO and host protocol remain unverified. Waveform: `build/irq_source_concurrency.vcd`.


## 11. Latest exact-head rerun — CI #749

CI #749 passed all seven jobs on `db08937aac2aa71e05133dd114a162e7bba3ad66`. Its Icarus job reran CPU UART polling and the simultaneous external/I²C/UART RX ISR regression successfully. The functional RX ISR design evidence was first introduced and independently recorded in CI #747; this later run confirms it remains passing on the current documentation/architecture-audit head. TX_DONE/error ISR coverage remains open.


## 12. IRQ_EN reserved-bit contract and hardening (9 December 2026)

The documented register map implements exactly three IRQ_EN controls: bit 0 RX_VALID, bit 1 TX_DONE, and bit 2 aggregate error. Bits [7:3] are reserved and read as zero; writes to those bits are ignored. The previous RTL kept a six-bit storage register even though bits [5:3] did not control any interrupt source. The register is now three bits wide and the read/write paths are explicitly masked to [2:0].

`tb/tb_uart_mmio.sv` now writes `0xF8` to IRQ_EN and requires zero readback and no IRQ side effect, then writes `0x07` and checks all three implemented enables read back correctly. This new regression is pending full CI validation on the next exact source head; no passing claim is made before that run completes.


## 13. Authoritative exact-head verification — CI #800 (9 December 2026)

The full [CI #800 run](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48382234441) passed 7/7 on exact tested head `98a3fa941a988ce31aee968a8a981aa656556552`. The Icarus job completed 77/77 steps. It reran the standalone UART 8N1 regression and specifically validated the IRQ_EN width correction: write 0xF8, require zero readback and no IRQ, then write 0x07 and require all three implemented enable bits to read back.

The same run passed CPU UART polling, simultaneous external/I²C/UART RX service, and the GNU RISC-V GCC UART Machine-ISR application: RX/TX_DONE/framing/overrun/config/TX-overrun causes, DATA read-clear, sticky W1C, seven Machine traps and 17 UART TX bytes. This supersedes the earlier RX-ISR-only historical status. Full Icarus log artifact: `16325765932`; GCC UART ISR evidence: `16325470773`.

This is RTL simulation with serial BFM, not a physical USB-to-UART link. It does not prove short external IRQ pulse capture or event FIFO.


## 14. Back-to-back RX and mid-frame reset hardening — CI #876 (11 December 2026)

[CI #876](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48741680206) completed 9/9 jobs on exact SHA 31a9644c49ca0c24abbd63ba56a93abfb44eae26.

The UART unit regression passed in both Icarus and Verilator, including two back-to-back 8N1 RX frames 0x96 then 0x69 with exactly one stop bit and no extra idle gap; RX_VALID/IRQ clear and re-arm; reset during a partial RX frame with no phantom byte followed by valid RX 0x6D; reset during TX_BUSY with idle-high TX and no false TX_DONE followed by valid TX 0x96. Existing 8N1, overrun retention, framing recovery, glitch rejection, busy TX rejection, BAUD_DIV and IRQ/W1C checks remained passing.

CI #875 failed at the immediate IRQ sample after RX_VALID changed. The captured VCD showed rx_valid and its derived continuous irq changing at the same timestamp 24595000. The testbench resumed after the nonblocking assignment but before the continuous expression settled in Icarus. A 1 ns sampling delay after each RX_VALID wait fixed the simulator scheduling race. No UART RTL change was made for this issue. CI #876 confirms the test passes in both simulators.

The same run passed the GCC bare-metal UART Machine ISR, concurrent external/I2C/UART source service, PC-control RTL end-to-end regression and remaining CI jobs. These are digital BFM results, not physical USB-UART or sensor bring-up.
