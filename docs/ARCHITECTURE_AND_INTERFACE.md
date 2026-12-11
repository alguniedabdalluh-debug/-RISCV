# RV32IM + Zicsr single-cycle core

## Baseline
- RV32, 32-bit datapath and 32 integer registers; x0 is hard-wired to zero.
- Current matrix: 54 instructions = 40 RV32I (including FENCE), 8 RV32M, 6 Zicsr. MRET is additional and not counted; FENCE.I is unsupported.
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
- CSR subset: mstatus, mie, mtvec, mscratch, mepc, mcause, mtval, mip read view (MEIP hardware-driven and read-only; writes ignored), mcycle/minstret writable machine counters (B00/B80/B02/B82) with read-only user aliases (C00/C80/C02/C82), mandatory machine identification reads (misa/mvendorid/marchid/mimpid/mhartid; all return zero) and read-only mconfigptr=0 (no published configuration data structure). The zero misa value is a permitted indication that misa is unimplemented, but requires a separate non-standard mechanism for software to discover supported ISA capabilities; no such platform mechanism is currently specified in this repository.
- MRET is implemented as a Machine-mode return instruction but is not included in the 54-instruction matrix count.
- One active-high, level-sensitive external interrupt input is passed through a two-flop synchronizer inside the core, marked with generic and Intel Quartus synchronizer attributes. The source must hold the request until serviced and deassert it before MRET to avoid immediate re-entry. Device-side acknowledgement remains platform-specific.

## Physical memory implementation gate

The core's combinational instruction/data read contract is intentional for the current single-cycle microarchitecture. It is also a physical FPGA feasibility constraint: Intel MAX 10 M9K and Cyclone IV M9K blocks implement fully synchronous SRAM modes and do not support asynchronous unregistered memory inputs. The legacy 16K x 32-bit asynchronous data RAM therefore cannot be assumed to infer into M9K on either reviewed board family while preserving the current core timing. The compact FPGA demo wrapper now defaults to 64×32-bit ROM and 64×32-bit RAM; the separate MMIO demo wrapper uses 128 ROM words (66 initialized) and 64 RAM words. See [ADR-002](ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md) for the open options and required Quartus proof. No target device or board is selected, so no device fit or timing result is available.

## Limitations / open engineering gates
- FENCE is supported with the conservative ordering-point semantics documented in ISA_BASELINE.md. FENCE.I, supervisor/user privilege, virtual memory, PMP, debug module, NMI, and bus retry/ready-valid protocol remain unsupported in the core.
- CSR WARL behavior is deliberately restricted to the M-mode subset.
- RV32M multiplication is implemented by a separate combinational radix-4 Booth unit with a six-level carry-save compressor tree and one final adder. The divider remains combinational and may dominate timing. Fmax cannot be claimed until a real FPGA part, constraints, and Quartus timing analysis exist.
- Board reset polarity/vector, interrupt synchronization, memory implementation and pinout must be reviewed after board selection.


## FPGA demonstration wrapper

`rtl/rv32_fpga_demo_top.sv` is the compact FPGA demonstrator. After ADR-003 it defaults to 64 × 32-bit instruction ROM and 64 × 32-bit data RAM (256 bytes each) at the separate Harvard windows starting at `0x80000000`. The older 256-word ROM / 16K-word RAM description below is historical and is not the compact default. The external port
list is deliberately small: clock, active-low reset, one external interrupt
input, and eight diagnostic LEDs. PC and retirement count are internal signals
used by the testbench through hierarchical observation; they are not external
board pins.

The memory read contract remains combinational and writes remain synchronous
with four byte strobes. This can prevent inference of embedded block RAM on
some FPGA families. The top-level contains no device, pin, I/O-standard, or
clock-period assignment until the exact board and FPGA part are selected.


## I2C and UART MMIO integration — added on 2026-12-08

The processor RTL remains a single-cycle core. I2C does not add a wait-state or ready/valid bus. A separate wrapper, \`rtl/rv32_mmio_i2c_demo_top.sv\`, decodes:
- I2C MMIO: \`0x40000000 .. 0x40000020\`, word-aligned registers.
- Local data RAM: \`DMEM_BASE\` (default \`0x80000000\`), 64 words (256 bytes) in this I2C demonstration wrapper. The optional \`DMEM_BASE\` parameter permits a distinct data aperture for a compiler-produced ELF image without changing existing firmware defaults.
- Instruction ROM: \`RESET_PC=0x80000000\`, 128 words in the I2C demonstration wrapper.

MMIO read data is combinational; writes are sampled through the existing data write strobes. The serial bus operation is a background FSM inside \`i2c_master_mmio\`. CPU software issues a command and polls STATUS or enables the level-sensitive peripheral interrupt. This preserves the existing core data-port timing contract.

The I2C peripheral base register offsets are 0x00 CTRL, 0x04 STATUS, 0x08 TXDATA, 0x0C RXDATA, 0x10 CLKDIV, 0x14 TARGET, 0x18 CMD, 0x1C IRQ_EN, and 0x20 IRQ_STATUS. The complete bit map and command encoding are in [I2C_MMIO_INTERFACE.md](I2C_MMIO_INTERFACE.md).

The wrapper ORs its peripheral IRQs (I²C and UART) with the external board IRQ before feeding the core's existing two-flop interrupt synchronizer. The composed level is `ext_irq | i2c_irq | uart_irq`; the CPU sees one combined external interrupt line, so software source identification and simultaneous-source handling require explicit tests. The I2C source is sticky/level-sensitive until the software W1C clears its enabled cause. The ISR waits for synchronization/deassertion before MRET.

Electrical boundary: the RTL exports \`scl_drive_low\` and \`sda_drive_low\`; it never drives a logic high. A physical board wrapper must map these controls to bidirectional open-drain pads (sink low or high impedance), add/verify pull-ups, check I/O voltage and sensor limits, and feed resolved SCL/SDA levels back into the peripheral. The \`tri1\` testbench is an ideal digital pull-up model only.

The exact-head standalone and system regressions passed in CI #626. This is not a Quartus fit or physical board/sensor test.


## UART MMIO integration

The separate MMIO wrapper instantiates `uart_mmio` at `0x40000100..0x40000114`, with `uart_rx` and `uart_tx` top-level ports and `uart_irq_debug`. The unit supports 8N1 TX/RX, LSB-first, programmable BAUD_DIV (minimum 8), status/error flags, RX read-to-clear, sticky W1C causes and IRQ enable. It is independently tested in CI #712. The original CPU/I²C-only regression leaves UART RX idle; the separate `tb_cpu_uart_mmio.sv` polling test and `tb_irq_source_concurrency.sv` RX-ISR/concurrent-source test now provide CPU-driven UART system evidence (see [CPU-to-UART integration](CPU_UART_INTEGRATION.md) and [UART MMIO interface](UART_MMIO_INTERFACE.md)).

## Bare-metal C requirement

The current 66-word `i2c_mmio_demo.hex` is a purpose-built encoded demonstration image, not a program compiled from C by RISC-V GCC. A genuine GCC bare-metal build, startup code, linker script, binary loading and execution test remain required.
