# G1 — RISC-V GCC bare-metal C bring-up

Status: implementation candidate added; awaiting exact-head GitHub Actions verification.

## Why this milestone exists

The approved graduation requirements call for a real C bare-metal application built with RISC-V GCC. Earlier Python-generated HEX programs validate RTL instruction execution and MMIO paths, but they do not satisfy that compiler/runtime deliverable.

## Implementation in this milestone

- `firmware/c_baremetal/start.S`: reset entry, stack initialization, BSS clear, and C entry call.
- `firmware/c_baremetal/main.c`: freestanding C exercising DMEM load/store, RV32M multiplication/division/remainder, and UART transmit.
- `firmware/c_baremetal/linker.ld`: separate IMEM/DMEM regions with current wrapper sizes and stack guard. The C test instance uses `DMEM_BASE=0x90000000`; the top default remains `0x80000000` for existing demos.
- `scripts/bin_to_memhex.py`: deterministic little-endian word-image conversion.
- `scripts/check_rv32_baremetal_image.py`: ELF, entry point, ISA-disassembly and image-depth checks.
- `tb/tb_c_baremetal_gcc.sv`: executes compiled ELF-derived images through the existing CPU+UART integration top.

## Acceptance gate

Do not mark G1 complete until the `rv32im-c-baremetal` CI job passes on the exact current PR-head commit, produces the ELF/MAP/disassembly/IMEM/DMEM artifacts, and the Icarus testbench prints `PASS C BARE-METAL GCC`.

## Scope limits

This first image is intentionally freestanding and no-libc. It demonstrates execution of C compiled by GNU RISC-V GCC and required RV32IM operations on the existing integration top. It does not yet provide a complete C standard-library environment, interrupt-driven C runtime, PC-host protocol, or physical FPGA validation.
