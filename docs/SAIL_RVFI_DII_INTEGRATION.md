# Sail RVFI-DII differential-check integration

## Purpose

This is the first executable connection between the DUT retirement trace and an
independent architectural implementation. It uses the Sail RISC-V simulator's
RVFI Direct Instruction Injection (RVFI-DII) socket protocol. Sail is pinned to
release **0.13.1**, matching the version documented by the current RISC-V ACT4
framework.

The CI job is named `sail-rvfi-dii-reference`. It downloads the trace artifact
from the Icarus job, installs the pinned Sail release, and runs
`scripts/sail_rvfi_dii_check.py`.

## Exact checked scope

The checker replays the first **23 sequential instructions** from the existing
`tb_top` smoke trace. These are:
- RV32I integer register/immediate arithmetic, shifts, comparisons, and logic;
- all eight RV32M arithmetic operations: MUL, MULH, MULHSU, MULHU, DIV, DIVU,
  REM, and REMU.

For every instruction, the script compares the Sail RVFI-DII response against
the DUT trace for:
- instruction word;
- trap flag (must be clear for this non-trapping prefix);
- destination register address and 32-bit write value;
- PC before and after execution.

Sail's DII model starts at `0x80000000`, whereas this DUT smoke test starts at
zero. The checker therefore validates Sail's sequential PC progression at its
DII base and separately validates that the DUT prefix itself advances by four
bytes. It does not falsely compare the two absolute address spaces.

The DII v1 response is 704 bits (88 bytes). The client sends 64-bit little-endian
instruction packets with command value 1, then decodes the documented v1
fields: instruction, trap, rd address/value, and PC read/write data. It
intentionally does not use `rvfi_order`: inspection of the pinned 0.13.1 Sail
DII sources shows that the packet is zero-initialized and this field is not
populated by the current v1 DII path. The checker therefore uses the explicit
DUT trace row index for pairing and checks the PC stream instead. The default
DII trace format is v1; no implicit protocol-version negotiation is assumed.

## Reproducibility and CI

- Sail source/release: [riscv/sail-riscv 0.13.1](https://github.com/riscv/sail-riscv/tree/0.13.1)
- Pinned Linux x86-64 binary asset:
  `sail-riscv-Linux-x86_64.tar.gz`
- The CI job checks the exact simulator version and that the selected default
  configuration advertises an `rv32im...` ISA string before replay.
- The DUT trace is produced by the existing Icarus simulation job and passed
  as a workflow artifact; the Sail job does not regenerate or modify it.

## What this does not prove

This is a **bounded tandem differential check**, not full-core equivalence and
not a complete RVFI implementation on the DUT.

It does not yet compare:
- branch/jump control flow or PC-relative instructions;
- loads, stores, memory ordering, or initialized data-memory state;
- CSR values, privilege transitions, synchronous exceptions, or interrupts;
- arbitrary/random programs or the complete 53-instruction project profile;
- the complete architectural state after arbitrary sequences.

It also does not integrate the external TestRIG test generator or ACT4. Sail's
RVFI-DII socket is used directly as the independent instruction-execution
oracle for this first slice. TestRIG/ACT4 require additional DUT configuration,
memory-map, test termination, and environment work; passing this job is not
ACT certification.

## Next extension gates

1. Add a second directed program covering branches, JAL/JALR, and U-type
   instructions, with an explicit PC-origin mapping.
2. Define a shared deterministic memory image and compare load/store address,
   masks, and data through RVFI-DII v2 or a normalized RVFI trace.
3. Add CSR and trap programs only after matching Sail's privilege/CSR reset
   configuration to the core's intentionally restricted machine-mode model.
4. Introduce seeded random instruction sequences after the directed reference
   adapter is stable.
5. Evaluate TestRIG/ACT4 candidate tests individually; do not call a selected
   subset a certification run.

## Reference protocol sources

- [Sail RISC-V RVFI-DII v1 packet definition](https://github.com/riscv/sail-riscv/blob/0.13.1/model/core/rvfi_dii_v1.sail)
- [Sail RISC-V RVFI-DII socket handler](https://github.com/riscv/sail-riscv/blob/0.13.1/c_emulator/rvfi_dii.cpp)
- [Sail RISC-V command-line options](https://github.com/riscv/sail-riscv/blob/0.13.1/c_emulator/cli_options.cpp)
- [RISC-V Formal Interface specification](https://github.com/YosysHQ/riscv-formal/blob/main/docs/source/rvfi.rst)
- [RISC-V ACT4 framework requirements](https://github.com/riscv/riscv-arch-test)


## Latest smoke-trace extension — passed
CI run [47029298885](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47029298885) passed the expanded `tb_top` replay. Sail processed 34 DII packets: the first 23 actual arithmetic instructions, seven NOP fillers replacing DUT memory events 23..29, then the taken BEQ, branch target ADDI, LUI, and AUIPC. All compared DUT instruction/result/PC fields matched. The memory events are explicitly not claimed as checked.


## TestRIG readiness audit (not yet integrated)

The upstream [TestRIG README](https://github.com/CTSRD-CHERI/TestRIG) describes a vengine that sends DII instruction streams to both a model and an implementation, then compares their returned execution traces. Its [RVFI-DII specification](https://github.com/CTSRD-CHERI/TestRIG/blob/master/RVFI-DII.md) imposes implementation-side requirements that this repository does not yet meet:

- consume instructions directly from the DII socket rather than fetching them from the normal instruction memory;
- return the execution packet over the same socket;
- reset GPRs, CSRs, memory, and PC on each `EndOfTrace` command;
- use the expected 64 KiB memory region at `0x80000000`.

The current core resets PC to zero by default and its testbenches provide separate small instruction/data arrays. The current Sail checker sends the DUT's already-captured instruction trace to Sail; it does **not** make the DUT a TestRIG implementation, and it does not run the external TestRIG vengine.

A real TestRIG integration therefore needs a separate simulation wrapper/transport adapter, a defined DII reset contract, a 64 KiB memory map, and a complete execution-trace encoder. These should be implemented and tested as a dedicated step rather than being implied by the existing Sail reference job.
