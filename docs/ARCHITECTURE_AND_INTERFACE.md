# RV32IM + Zicsr single-cycle core

## Baseline
- RV32, 32-bit datapath and 32 integer registers; x0 is hard-wired to zero.
- 53 selected instructions: 39 selected RV32I (FENCE excluded), 8 RV32M, 6 Zicsr.
- SystemVerilog RTL. One instruction commits at one rising edge, except trap entry.
- Platform-independent. No board/device/pinout/clock target is assumed.

## Memory contract
- Harvard instruction and data ports with combinational read data. This is a deliberate single-cycle interface contract; many FPGA embedded block RAMs use synchronous reads, so the final memory implementation may require distributed logic or a future latency-aware core/memory redesign.
- Data address output is word aligned. dmem_wstrb[n] selects byte lane n of dmem_wdata at the active edge.
- No wait states, ready/valid protocol, cache, MMIO bridge, or access-fault input exists in this baseline.

## Reset and machine traps
- Active-low asynchronous reset; provisional reset PC is 0x00000000.
- Implemented synchronous causes: instruction-address-misaligned (0), illegal instruction (2), breakpoint (3), load-address-misaligned (4), store-address-misaligned (6), ECALL from M-mode (11).
- CSR subset: mstatus, mie, mtvec, mscratch, mepc, mcause, mtval, mip read view, mcycle/minstret read views.
- MRET is implemented as a control instruction but is not included in the 53-instruction count.
- One active-high, level-sensitive external interrupt input is passed through a two-flop synchronizer inside the core, marked with generic and Intel Quartus synchronizer attributes. The source must hold the request until serviced and deassert it before MRET to avoid immediate re-entry. Device-side acknowledgement remains platform-specific.

## Limitations / open engineering gates
- No FENCE, supervisor/user privilege, virtual memory, PMP, debug module, NMI, bus access-fault handling, or external peripheral bus.
- CSR WARL behavior is deliberately restricted to the M-mode subset.
- RV32M multiplication is implemented by a separate combinational radix-4 Booth unit with a six-level carry-save compressor tree and one final adder. The divider remains combinational and may dominate timing. Fmax cannot be claimed until a real FPGA part, constraints, and Quartus timing analysis exist.
- Board reset polarity/vector, interrupt synchronization, memory implementation and pinout must be reviewed after board selection.
