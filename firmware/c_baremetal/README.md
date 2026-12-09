# RV32IM bare-metal C acceptance image

This is the first real C-to-RTL execution path for the graduation project. It is freestanding C built with the GNU RISC-V cross compiler, not a Python-generated instruction list.

## Target contract

- ISA: `rv32im_zicsr` (32-bit, integer base, multiply/divide, selected CSR extension enabled for the target).
- ABI: `ilp32`.
- Entry point: `0x80000000`.
- Integration top: `rv32_mmio_i2c_demo_top`.
- Instruction memory: 128 x 32-bit words (512 bytes) at `0x80000000`.
- Data memory: 64 x 32-bit words (256 bytes) at `0x90000000`, selected by the integration-top `DMEM_BASE` parameter for this compiler acceptance image. Existing firmware keeps the historical default `0x80000000`.
- Stack: top at `0x90000100` (end of DMEM), with the upper 64 bytes reserved by the linker assertion.
- UART: base `0x40000100`; BAUD_DIV offset `0x08`; CTRL offset `0x0C`; STATUS offset `0x04`; DATA offset `0x00`.

The top has physically separate IMEM and DMEM arrays. For a single ELF file, the test instance maps DMEM to `0x90000000` so the ELF sections have non-overlapping virtual addresses; the top parameter defaults to `0x80000000` for all legacy firmware. The build generates two `$readmemh` images: `.text` goes to IMEM; `.rodata` and `.data` go to DMEM. Startup clears `.bss` in DMEM. This must not be collapsed into one flat HEX image.

## Build

On Ubuntu 22.04/24.04:

```sh
sudo apt-get update
sudo apt-get install -y gcc-riscv64-unknown-elf binutils-riscv64-unknown-elf iverilog
make -f firmware/c_baremetal/Makefile verify
```

The Makefile can be run from the repository root. Override `CROSS_COMPILE` when using a differently prefixed GNU toolchain.

## Checks and acceptance

The build guard requires an ELF32 RISC-V executable at `0x80000000`, verifies that the disassembly contains `mul`, `divu`, and `remu`, and checks exact memory image depths. `tb/tb_c_baremetal_gcc.sv` then executes that compiled image on the production single-cycle CPU + UART MMIO top. It checks:

1. Real compiled C executes without a trap.
2. CPU stores and reloads operands from DMEM.
3. RV32M `MUL`, `DIVU`, and `REMU` yield known values.
4. `.rodata` is initialized into the separate data-memory image and the C banner is transmitted as real UART 8N1 frames.
5. The C program publishes `0xC0DEC0DE` only after all checks and UART transfer complete.

The simulation is not a physical UART/PC test and does not establish an approved PC protocol. The firmware deliberately uses no libc or hosted services. This first acceptance image is deliberately small enough for the existing 512-byte IMEM and 256-byte DMEM windows.
