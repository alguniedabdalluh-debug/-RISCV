# RV32IM PC Control Protocol v1

**Status:** implementation baseline for the PC-control graduation-project requirement.  
**Transport:** asynchronous UART 8N1 over a USB-to-UART bridge.  
**UART MMIO:** `0x40000100..0x40000114`.  
**I2C MMIO:** `0x40000000..0x40000020`.  
**Firmware:** `firmware/pc_control/main_pc_control.c`.

## 1. Responsibility and topology

The PC application is the command initiator. It sends framed requests over USB-serial. The RV32IM CPU receives bytes through UART MMIO DATA, validates each frame, executes an authorized I2C operation through I2C MMIO, and returns a framed response. The CPU remains the sole I2C bus controller. The PC never drives SCL/SDA and cannot access arbitrary MMIO addresses.

Topology: PC application -> USB/UART -> UART MMIO -> RV32IM firmware -> I2C MMIO master -> I2C sensor. The response follows the reverse path.

The v1 profile is bounded: one request at a time, one-byte sensor register operations, 7-bit I2C addressing, Standard-mode 100 kHz profile, UART 115200 8N1, and no DMA/FIFO assumptions. UART RX is a one-byte holding register, so firmware drains RX continuously. The host must wait for the response before sending the next request.

## 2. Frame format

All fields are byte-oriented; CRC is transmitted low byte first.

| Byte(s) | Field | Value / meaning |
|---|---|---|
| 0 | SOF0 | `0xA5` |
| 1 | SOF1 | `0x5A` |
| 2 | VERSION | `0x01` |
| 3 | TYPE | command or response type |
| 4 | SEQUENCE | 8-bit request sequence, echoed by response |
| 5 | LENGTH | payload byte count, 0..16 |
| 6.. | PAYLOAD | exactly LENGTH bytes |
| final 2 | CRC16 | CRC-16/CCITT-FALSE over VERSION through final payload byte; little-endian |

CRC parameters: polynomial `0x1021`, initial `0xFFFF`, no reflection, xorout `0x0000`. Check vector: ASCII `123456789` produces `0x29B1`.

A response uses `TYPE = request TYPE | 0x80`; its payload begins with a one-byte status code. The response sequence matches the request sequence. There is no unsolicited event stream in v1.

Maximum frame size is 24 bytes: 6-byte header + 16-byte payload + 2-byte CRC. Receiver searches for SOF, validates length before waiting for the rest, and validates CRC before dispatch. Firmware applies a 250,000-cycle inter-byte timeout (5 ms at the 50 MHz system-clock profile). If a partial frame receives no next byte before this deadline, it is discarded and the parser returns to SOF search; a subsequent complete frame can then be accepted normally. This is an inter-byte idle-gap timeout, not a maximum total frame-transmission time. Bad CRC returns `BAD_CRC` when the header is usable. Invalid version returns `UNSUPPORTED`. Host decoder tolerates fragmented reads, noise before SOF and CRC failures.

## 3. Command set

| Type | Name | Request payload | Successful response data (after status byte) |
|---:|---|---|---|
| `0x01` | PING | empty | empty |
| `0x02` | GET_INFO | empty | [protocol_version, isa_entries, feature_flags, max_payload, i2c_profile] |
| `0x10` | I2C_READ_REG | [address7, register] | [value] |
| `0x11` | I2C_WRITE_REG | [address7, register, value] | empty |
| `0x12` | GET_STATUS | empty | [i2c_status, i2c_irq_status, uart_status] |

GET_INFO v1 values: protocol version 1, ISA matrix entries 54, feature flags 0x07 (RV32IM/Zicsr, UART and I2C), maximum payload 16, I2C profile 1 (7-bit Standard-mode nominal 100 kHz). These are profile identifiers, not dynamic discovery of arbitrary optional hardware.

## 4. Status codes

| Code | Name | Meaning |
|---:|---|---|
| 0 | OK | Request completed |
| 1 | BAD_LENGTH | Payload length does not match command |
| 2 | BAD_ARGUMENT | Address or argument outside supported range |
| 3 | I2C_NACK | Target did not acknowledge an address/data byte |
| 4 | I2C_TIMEOUT | I2C controller timed out or bounded firmware poll expired |
| 5 | I2C_CONTROLLER | I2C command/state error |
| 6 | UNSUPPORTED | Unknown command or unsupported protocol version |
| 7 | BAD_CRC | Request CRC mismatch |

No response is generated for a frame that cannot be safely delimited (e.g. oversized length before a complete frame). Parser re-enters SOF search.

## 5. I2C transaction semantics

READ_REG uses START, address+W, register pointer, repeated START, address+R, one-byte READ with final NACK, RXDATA read, and STOP. WRITE_REG uses START, address+W, register pointer, data byte, and STOP. Firmware checks DONE/NACK/TIMEOUT/CMD_ERR after each controller command, bounds every poll, and attempts STOP after transaction error.

The v1 commands do not expose arbitrary I2C opcodes, arbitrary MMIO writes, ten-bit addresses, multi-byte burst reads, multi-controller arbitration, or raw bus pin control. Address must be 0..127.

## 6. Timing and flow control

UART uses 115200 baud, 8 data bits, no parity, one stop bit. At the 50 MHz system-clock profile, BAUD_DIV is 434 cycles/bit. CPU firmware processes one byte at a time; host sends one complete request and waits for its matching response before sending the next. There is no RTS/CTS or XON/XOFF.

I2C profile 1 uses divider 249 for nominal 100 kHz at 50 MHz. Physical timing/electrical compliance requires board-level pull-up, voltage, rise-time and sensor checks if physical hardware is used.

## 7. Error and recovery policy

- Incomplete frame: if no byte arrives for 250,000 system cycles (5 ms at 50 MHz), discard the partial frame and return to SOF search; the next complete frame can be received independently.
- CRC failure: reject command; return BAD_CRC if header is parseable; do not touch I2C.
- Unsupported command/version: return UNSUPPORTED.
- Wrong command length: return BAD_LENGTH; do not touch I2C.
- Invalid 7-bit address: return BAD_ARGUMENT; do not touch I2C.
- NACK/controller timeout: best-effort STOP, return corresponding status; no success payload.
- Host timeout: report timeout; host may issue GET_STATUS/PING after target and UART are idle. It must not assume an earlier I2C write was rolled back.
- Sequence mismatch: host ignores unrelated/stale responses.
- RX overrun: host pacing is mandatory; firmware continuously drains RX. RX overrun is exposed through GET_STATUS.

## 8. Security boundary

This is a local engineering control link, not an authenticated security protocol. CRC detects accidental corruption; it is not authentication or cryptographic integrity. Firmware exposes only a fixed command allow-list and never accepts arbitrary addresses or code execution. Any network bridge or remote-control deployment requires a separate threat model and authentication design.

## 9. Verification plan

Host tests cover CRC check vector, empty/non-empty frames, fragmented reads, noise resynchronization, CRC rejection/recovery and payload bounds. Fake-serial client tests cover PING, GET_INFO, GET_STATUS, READ_REG, WRITE_REG, sequence/type mismatch, timeout, CRC failure, malformed status and command-specific response lengths. Bare-metal GCC tests verify ELF32/RISC-V, linker memory bounds, generated IMEM/DMEM images and actual execution on the production CPU. System Icarus test drives the UART pins and observes responses while the I2C sensor BFM verifies the bus transaction, including READ_REG, WRITE_REG data/ACK/STOP and truncated-frame timeout recovery. Required cases: PING, GET_INFO, sensor register read/write, malformed CRC, wrong length, unsupported command, NACK, timeout and incomplete-frame resynchronization. No case is considered passed until its testbench/log and exact CI SHA are recorded.


## 10. Verified implementation and end-to-end regression — CI #800 (9 December 2026)

The PC-control stack passed on exact tested head `98a3fa941a988ce31aee968a8a981aa656556552` in [CI #800](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48382234441), 7/7 jobs.

- Host unit tests: 14 total (nine FakeSerial/SerialClient and five protocol tests), all passed.
- Firmware: GNU `riscv64-unknown-elf-gcc` bare-metal build and ELF/image verification passed.
- End-to-end: the production RV32IM core receives the framed UART command, executes I²C through MMIO and responds over UART. The test reads sensor-BFM register 0x02 as 0x5A, writes 0xC3 to register 0x03 and checks ACK/STOP.
- Parser robustness: a partial request is discarded after the 250,000-cycle inter-byte timeout; the following PING is parsed and its response passes sequence/status/CRC checks.

Icarus prints `PASS PC CONTROL`. Evidence package `rv32im-pc-control-evidence`: artifact ID `16323672747`. This proves the host client at FakeSerial/unit level and the CPU/UART/I²C data path in RTL simulation. It does **not** prove an actual PC/USB-to-UART cable, physical sensor, or FPGA board deployment.


## 11. SerialClient deadline hardening — commit 1fd346b (11 December 2026)

The deeper host-library audit found that a request timeout did not bound pySerial calls when the serial port used blocking defaults (timeout=None or write_timeout=None). The CLI configured finite values, but direct users of SerialClient were not protected. The corrected implementation validates a finite positive timeout, starts the deadline before the write, temporarily limits both write_timeout and read timeout to the remaining budget, restores the caller's original settings in a finally block, and avoids busy spinning when a non-blocking read returns no data.

New tests cover blocking read, blocking write and rejection of zero, negative, infinite and NaN timeout arguments. Local Python verification passes 17/17 (12 SerialClient cases plus five protocol tests). This update is pending exact-head CI #877 and must not be represented as a CI PASS before that run succeeds.

The latest prior full-system digital evidence is [CI #876](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48741680206), successful 9/9 on exact SHA 31a9644c49ca0c24abbd63ba56a93abfb44eae26. It covers the CPU/UART/I2C BFM path, not a physical USB-UART connection or real sensor.
