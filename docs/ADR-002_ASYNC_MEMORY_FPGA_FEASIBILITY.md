# ADR-002: Single-cycle asynchronous memory contract versus FPGA memory resources

- Status: **Open blocker for physical FPGA implementation**
- Date: 2026-12-04
- Scope: FPGA implementation of the existing single-cycle 32-bit RV32 core
- Related: `rtl/rv32im_zicsr_singlecycle_core.sv`, `rtl/rv32_fpga_demo_top.sv`, `RISCV_FPGA_Demo.qsf`

## Context

The current core is designed around a single-cycle memory contract:

- Instruction memory read data is available combinationally from the current PC.
- Data memory read data is available combinationally from the current aligned data address.
- Data writes occur synchronously on the rising edge with four byte strobes.
- The board-neutral FPGA demo instantiates a 256 x 32-bit instruction ROM and a 16,384 x 32-bit data RAM (64 KiB).
- The data RAM alone stores 524,288 bits (512 Kib), before any implementation overhead. The instruction ROM stores another 8,192 bits.

The asynchronous-read contract is functionally exercised by simulation. It has **not** been fitted to a selected Intel FPGA device.

## Verified platform constraint

Intel's MAX 10 Embedded Memory User Guide states that M9K blocks implement fully synchronous SRAM modes and do not support asynchronous (unregistered) memory inputs. See the [official MAX 10 M9K operation-mode specification](https://docs.altera.com/r/docs/683431/current/max-10-embedded-memory-user-guide/intel-max-10-embedded-memory-operation-modes?contentId=xqYpBW5UP4pS496i79iq0Q).

This is not unique to MAX 10. The Cyclone IV Device Handbook, Chapter 3, also states that Cyclone IV M9K blocks implement fully synchronous SRAM and do not support asynchronous (unregistered) memory inputs; see the [Cyclone IV Device Handbook, Volume 1, Chapter 3](https://www.intel.com/content/www/us/en/content-details/654744/cyclone-iv-device-handbook-volume-1-chapter-3-memory-blocks.html) and the [EP4CE22 device handbook excerpt](https://datasheet.octopart.com/EP4CE22F17C8N-Intel-datasheet-138103994.pdf#page=43).

This matters to both board candidates in the current review: DE10-Lite uses MAX 10 10M50; DE0-Nano uses Cyclone IV EP4CE22. Their embedded M9K memories share the synchronous-input limitation. A combinational read from the inferred `dmem` array therefore cannot simply be assumed to map to M9K while preserving the current timing semantics. Quartus may map some or all of the storage to logic/registers or reject/reshape an inference pattern. No Quartus compile has been run, so no exact resource estimate or fitter result is known.

The DE10-Lite vendor page lists a MAX 10 10M50 device, 50K logic elements, 1,638 Kbit M9K memory, USB-Blaster, and 64 MB SDRAM at a listed base price of USD 140 (academic price USD 82). The board is already at the project's USD 140 total budget before shipping, and shipping to Yemen has not been verified. See the [Terasic DE10-Lite specifications and price](https://www.terasic.com.tw/cgi-bin/page/archive.pl?Language=English&No=1021&PartNo=2%2F1000).

The DE0-Nano vendor page lists a Cyclone IV EP4CE22 with 22,320 logic elements, 594 Kbit embedded memory, 32 MB SDRAM, USB-Blaster, and a listed base price of USD 108 (academic price USD 87). The vendor's current order page marks both standard and academic kits **out of stock**, with a displayed expected availability date of **2027-01-15**. Shipping to Yemen is not confirmed. See the [Terasic DE0-Nano specifications](https://www.terasic.com.tw/cgi-bin/page/archive.pl?Language=English&No=593&PartNo=2) and [current order/stock listing](https://www.terasic.com.tw/cgi-bin/page/archive.pl?CategoryNo=139&Language=English&No=593I&PartNo=7).

The FPGA demo arrays contain 524,288 data-RAM bits plus 8,192 instruction-ROM bits, 532,480 bits (520 Kib) in total before any additional state or implementation overhead. The DE0-Nano vendor's nominal 594 Kbit embedded-memory figure is larger than this raw bit count, but this comparison is not proof of mapping: M9K read latency, block granularity, byte-enable configuration, ROM/RAM port shape, register-file logic, routing and timing still require a Quartus implementation. The DE10-Lite lists 1,638 Kbit M9K; its larger nominal capacity does not remove the asynchronous-read limitation. On-board SDRAM is synchronous external memory and needs a controller and latency handling; it is not a drop-in substitute for the current combinational read port.

## Consequences

A board purchase cannot, by itself, close the physical design. The team must first settle the memory/core contract and then verify it on the exact device.

The following options remain open; none is silently selected by this ADR:

1. **Preserve the single-cycle core contract and reduce on-chip demo RAM size.** A smaller memory implemented in FPGA logic may be feasible for a compact demo, but the size must be selected after a Quartus fit. The 64 KiB simulation/DII memory can remain as a verification model even if the physical demo uses a smaller map. This creates a distinction between simulation memory capacity and physical demo capacity that must be documented.
2. **Preserve 64 KiB and use external asynchronous SRAM, if the chosen board provides or can safely interface to it.** This requires confirming actual board resources, voltage levels, connector pinout, timing, and an external memory interface. The currently shortlisted Terasic boards list SDRAM, not a directly exposed asynchronous SRAM device.
3. **Change the memory/core timing contract to use synchronous embedded memory or SDRAM.** This requires a latency-aware microarchitecture (e.g. a multi-cycle memory stage, wait/ready protocol, or pipeline/handshake). That is an architectural change to the current single-cycle design and must be explicitly approved; it is not a local RAM replacement.

## Decision gate before board selection / physical release

Do not finalize the FPGA board or claim board readiness until all of the following are available:

- A selected exact FPGA part and vendor development board.
- A documented decision on on-chip memory size and whether the core remains single-cycle.
- A Quartus Analysis & Synthesis report showing actual ROM/RAM inference and logic usage.
- A Fitter report with device utilization and no resource-fit errors.
- TimeQuest timing constraints and reports showing worst setup/hold paths, slack and achievable clock frequency.
- Verified pin assignments, I/O standards, oscillator frequency, reset polarity and interrupt source policy.
- A generated programming file and physical board smoke/regression tests.

## Current status

- The current RTL/testbench and board-neutral FPGA demo pass bounded CI simulation and structural checks.
- No Quartus Analysis & Synthesis, Fitter, TimeQuest, `.sof` generation or physical board programming has been performed.
- The board model remains unselected. The USD 140 ceiling includes shipping to Yemen; the vendor base prices above do not establish landed cost.
- Therefore this ADR is **open** and physical FPGA completion remains blocked on the memory-interface/platform decision.
