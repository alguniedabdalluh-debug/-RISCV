# UART MMIO Peripheral — Interface and Verification Specification
**Status date:** 8 December 2026  
**RTL:** `rtl/uart_mmio.sv`  
**Unit test:** `tb/tb_uart_mmio.sv`  
**Top integration:** `rtl/rv32_mmio_i2c_demo_top.sv`  
**Verified checkpoint:** CI #712, SHA `285795d3a08d552b491615224ece41e24faffa61`.

## 1. Scope and verified boundary

The UART is a synthesizable, memory-mapped, full-duplex serial peripheral with 8N1 framing. It is now instantiated in the board-neutral RV32 top and its interrupt output is combined with external and I²C interrupt levels. The standalone UART testbench passes on CI #712.

Important distinction: the unit-level UART function and RTL top-level hookup are verified. The current CPU/I²C top test leaves UART RX idle-high and checks idle TX/no spurious UART IRQ. It does not yet issue UART register transactions from CPU firmware. Therefore CPU-to-UART software integration, UART ISR handling by the CPU, and PC-host communication are still open.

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

The core currently receives a combined level, not a per-source vector. Software must identify and clear pending peripheral causes by reading peripheral status/IRQ registers. Test simultaneous asserted sources and re-trap behavior before relying on multiple peripherals concurrently.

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

1. CPU firmware writes CTRL/BAUD_DIV/IRQ_EN/DATA through the real core MMIO path and confirms transmitted serial waveform.
2. Serial BFM injects a byte; CPU observes RX_VALID, reads DATA, and validates the byte and read-to-clear behavior.
3. CPU receives UART IRQ in Machine mode, identifies UART source, services/clears it, executes MRET and avoids immediate re-trap.
4. TX_DONE IRQ, framing-error IRQ, overrun IRQ and error W1C are checked through the CPU's CSR/trap path.
5. Simultaneous external, I²C and UART IRQ tests verify source identification/clearing and no interrupt starvation.
6. Host-side PC program/protocol test is added only after the registration form's PC-interface meaning and protocol are confirmed.

Until those tests pass, report UART as **unit-tested and top-integrated**, not as a fully software-validated PC communication subsystem.

## 8. CPU-driven polling integration regression

A new full-system regression has been added in `tb/tb_cpu_uart_mmio.sv`. Unlike the standalone UART test, it runs an instruction image through the production single-cycle CPU and the real top-level MMIO decoder.

The generated 26-word RV32I firmware (`scripts/make_uart_mmio_demo.py`, `firmware/uart_mmio_demo.hex`) writes BAUD_DIV and CTRL, transmits byte `0xA5`, polls TX_DONE, receives a host-BFM byte `0x3C), polls RX_VALID, reads DATA and checks read-to-clear, compares the received byte, then records the result in data RAM. The BFM samples the actual top-level TX pin and drives the RX pin with 8N1 timing.

The test also checks UART configuration, CPU registers, sticky error flags, IRQ inactivity while IRQ_EN is zero, and absence of unexpected traps. Reproduction commands and the VCD signal list are in `docs/CPU_UART_INTEGRATION.md`.

**Status at this commit:** test, firmware and CI workflow step added; waiting for the first exact-head CI result. This does not yet cover Machine-mode UART ISR or simultaneous interrupt sources.
