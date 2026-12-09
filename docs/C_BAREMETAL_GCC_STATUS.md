# G1 — RISC-V GCC bare-metal C bring-up

Status: PASS — GNU RISC-V GCC build and RTL execution verified in GitHub Actions CI #753 on exact head `96c5a47e364a03bceea4112a8f63e4e4042126a8`.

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

G1 acceptance gate passed in CI #753 (run `48322280842`): the GNU cross-build completed, the ELF/ISA/image audit passed, and Icarus printed `PASS C BARE-METAL GCC: 13 UART bytes, DMEM data load/store, RV32M MUL/DIVU/REMU, PASS marker, retired=2334`.

## Scope limits

This first image is intentionally freestanding and no-libc. It demonstrates execution of C compiled by GNU RISC-V GCC and required RV32IM operations on the existing integration top. It does not yet provide a complete C standard-library environment, interrupt-driven C runtime, PC-host protocol, or physical FPGA validation.


## Exact verification evidence

- Workflow: [CI #753](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48322280842) — 7/7 jobs PASS.
- Tested commit: `96c5a47e364a03bceea4112a8f63e4e4042126a8`.
- Icarus job: `148367773466`, steps 57–60 all PASS.
- Toolchain: GNU `riscv64-unknown-elf-gcc`; target `-march=rv32im_zicsr -mabi=ilp32`.
- The ELF is ELF32/RISC-V, entry `0x80000000`; disassembly contains `mul`, `divu`, `remu`; images are exactly 128 IMEM words and 64 DMEM words.
- Simulation checks the 13 UART bytes `RV32 C PASS\r\n`, DMEM store/load, expected arithmetic results, RAM marker `0xC0DEC0DE`, UART ready/TX_DONE/no error flags and no trap.
- Artifact: [rv32im-gcc-baremetal-evidence](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48322280842/artifacts/16295435068), ID `16295435068`, SHA-256 `b611616d7903dd13dd2729fe229c895e0394e5d2414b1c633ca0e5605994e61d`.
- This is bounded RTL simulation evidence, not a physical UART/PC/FPGA test.


## G2 — CPU-driven I2C sensor transaction (verified in CI #755)

The separate `main_i2c.c` image performs the sensor transaction from C through the production CPU MMIO port. CI #755 verified GNU GCC build and Icarus execution on the exact commit, including sensor value `0x5A`, repeated START, final NACK, STOP, one Machine-mode DONE interrupt, W1C/MRET, and the 15-byte UART banner. The direct-mode vector is `0x800007C0`; the ISR preserves `t0/t1` and stack state. Detailed evidence is recorded in `docs/C_BAREMETAL_I2C_STATUS.md` and the synchronized validation matrix.


## G1 revalidated with G2 in CI #755

The original G1 C program was rebuilt and executed again in the same Icarus job as G2. Its exact success line was `PASS C BARE-METAL GCC: 13 UART bytes, DMEM data load/store, RV32M MUL/DIVU/REMU, PASS marker, retired=2334`. New artifact `rv32im-gcc-baremetal-evidence`, ID `16298061052`, SHA-256 `61095b0cb3a639ed4bcce8d49f3526fdaf60dc815307988511ef6670ec7c6be5`.


## Latest revalidation — CI #760

G1 was rebuilt and executed again on exact tested head `1cd884c50cadc5cd65300092da6a8c3e23f579da` in [CI #760](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48340964873). Exact result remained `PASS C BARE-METAL GCC: 13 UART bytes, DMEM data load/store, RV32M MUL/DIVU/REMU, PASS marker, retired=2334`. Latest G1 bundle is included in artifact `rv32im-gcc-baremetal-evidence`, ID `16304241834`. The same run also passed G2 and G3; see the I²C and UART ISR status documents. This remains RTL simulation, not physical hardware validation.
