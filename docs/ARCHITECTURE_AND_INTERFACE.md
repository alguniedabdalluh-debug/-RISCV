# RV32IM + Zicsr single-cycle core

## Baseline
- RV32, 32-bit datapath and 32 integer registers; x0 is hard-wired to zero.
- 53 selected instructions: 39 selected RV32I (FENCE excluded), 8 RV32M, 6 Zicsr.
- SystemVerilog RTL. One instruction commits at one rising edge, except trap entry.
- Platform-independent. No board/device/pinout/clock target is assumed.

## Memory contract
- Harvard instruction and data ports with combinational read data. This is a deliberate single-cycle interface contract; many FPGA embedded block RAMs use synchronous reads, so the final memory implementation may require distributed logic or a future latency-aware core/memory redesign.
- Data address output is word aligned. dmem_wstrb[n] selects byte lane n of dmem_wdata at the active edge.
- The core exposes `imem_access_fault` and `dmem_access_fault` inputs. Instruction-fetch faults raise cause 1; load and store access faults raise causes 5 and 7, respectively, and place the faulting PC/effective address in `mtval`. Misalignment and illegal-instruction exceptions retain priority over data access faults. The FPGA demo wrapper asserts these inputs for addresses outside its configured ROM/RAM windows. There is no wait-state, ready/valid, retry, cache, MMIO bridge, or external peripheral-bus protocol.

## Reset and machine traps
- The core uses active-low asynchronous reset. The FPGA demo wrapper adds a two-flop reset-release synchronizer: assertion is asynchronous and immediate, while deassertion is synchronized and reaches the core after two rising clock edges. Core unit testbenches and the simulation-only DII endpoint drive the core reset directly. The core parameter `RESET_PC` defaults to
  `0x00000000` for the core unit testbenches; the FPGA demo wrapper overrides
  it to `0x80000000`. The simulation-only DII endpoint also uses
  `0x80000000` as its required injection entry PC.
- Implemented synchronous causes: instruction-address-misaligned (0), illegal instruction (2), breakpoint (3), load-address-misaligned (4), store-address-misaligned (6), ECALL from M-mode (11).
- CSR subset: mstatus, mie, mtvec, mscratch, mepc, mcause, mtval, mip read view (MEIP hardware-driven and read-only; writes ignored), mcycle/minstret writable machine counters (B00/B80/B02/B82) with read-only user aliases (C00/C80/C02/C82), mandatory machine identification reads (misa/mvendorid/marchid/mimpid/mhartid; zero-valued implementation) and read-only mconfigptr=0 (no published configuration data structure).
- MRET is implemented as a control instruction but is not included in the 53-instruction count.
- One active-high, level-sensitive external interrupt input is passed through a two-flop synchronizer inside the core, marked with generic and Intel Quartus synchronizer attributes. The source must hold the request until serviced and deassert it before MRET to avoid immediate re-entry. Device-side acknowledgement remains platform-specific.

## Physical memory implementation gate

The core's combinational instruction/data read contract is intentional for the current single-cycle microarchitecture. It is also a physical FPGA feasibility constraint: Intel MAX 10 M9K and Cyclone IV M9K blocks implement fully synchronous SRAM modes and do not support asynchronous unregistered memory inputs. The demo's 16K x 32-bit asynchronous data RAM therefore cannot be assumed to infer into M9K on either reviewed board family while preserving the current core timing. See [ADR-002](ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md) for the open options and required Quartus proof. No target device or board is selected, so no device fit or timing result is available.

## Limitations / open engineering gates
- No FENCE, supervisor/user privilege, virtual memory, PMP, debug module, NMI, bus retry/ready-valid protocol, or external peripheral bus.
- CSR WARL behavior is deliberately restricted to the M-mode subset.
- RV32M multiplication is implemented by a separate combinational radix-4 Booth unit with a six-level carry-save compressor tree and one final adder. The divider remains combinational and may dominate timing. Fmax cannot be claimed until a real FPGA part, constraints, and Quartus timing analysis exist.
- Board reset polarity/vector, interrupt synchronization, memory implementation and pinout must be reviewed after board selection.


## FPGA demonstration wrapper

`rtl/rv32_fpga_demo_top.sv` wraps the core with a 256 x 32-bit instruction
ROM and a 16K x 32-bit (64 KiB) data RAM at `0x80000000`. The external port
list is deliberately small: clock, active-low reset, one external interrupt
input, and eight diagnostic LEDs. PC and retirement count are internal signals
used by the testbench through hierarchical observation; they are not external
board pins.

The memory read contract remains combinational and writes remain synchronous
with four byte strobes. This can prevent inference of embedded block RAM on
some FPGA families. The top-level contains no device, pin, I/O-standard, or
clock-period assignment until the exact board and FPGA part are selected.


## I2C MMIO integration — added on 2026-12-08

The processor RTL remains a single-cycle core. I2C does not add a wait-state or ready/valid bus. A separate wrapper, \`rtl/rv32_mmio_i2c_demo_top.sv\`, decodes:
- I2C MMIO: \`0x40000000 .. 0x40000020\`, word-aligned registers.
- Local data RAM: \`0x80000000\`, 64 words (256 bytes) in this I2C demonstration wrapper.
- Instruction ROM: \`RESET_PC=0x80000000\`, 128 words in the I2C demonstration wrapper.

MMIO read data is combinational; writes are sampled through the existing data write strobes. The serial bus operation is a background FSM inside \`i2c_master_mmio\`. CPU software issues a command and polls STATUS or enables the level-sensitive peripheral interrupt. This preserves the existing core data-port timing contract.

The I2C peripheral base register offsets are 0x00 CTRL, 0x04 STATUS, 0x08 TXDATA, 0x0C RXDATA, 0x10 CLKDIV, 0x14 TARGET, 0x18 CMD, 0x1C IRQ_EN, and 0x20 IRQ_STATUS. The complete bit map and command encoding are in [I2C_MMIO_INTERFACE.md](I2C_MMIO_INTERFACE.md).

The wrapper ORs its peripheral IRQ with the external board IRQ before feeding the core's existing two-flop interrupt synchronizer. The I2C source is sticky/level-sensitive until the software W1C clears its enabled cause. The ISR waits for synchronization/deassertion before MRET.

Electrical boundary: the RTL exports \`scl_drive_low\` and \`sda_drive_low\`; it never drives a logic high. A physical board wrapper must map these controls to bidirectional open-drain pads (sink low or high impedance), add/verify pull-ups, check I/O voltage and sensor limits, and feed resolved SCL/SDA levels back into the peripheral. The \`tri1\` testbench is an ideal digital pull-up model only.

The exact-head standalone and system regressions passed in CI #626. This is not a Quartus fit or physical board/sensor test.
