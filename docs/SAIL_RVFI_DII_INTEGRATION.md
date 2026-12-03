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

The CI checker consumes two independent DUT retirement traces.

### 1. `tb_top` mixed smoke trace
- The first 23 sequential instructions are replayed exactly: RV32I integer arithmetic, shifts, comparisons, logic, and all eight RV32M operations.
- Seven memory instructions at DUT events 23..29 are replaced by NOP fillers only to preserve the PC position; their memory/register effects are not compared.
- The taken BEQ at event 30, its target ADDI, LUI, and AUIPC are then replayed and compared.
- Sail receives 34 DII packets total for this trace.

### 2. `tb_rv32i_extended` trace
- The 61-event executed trace is replayed through Sail.
- All six branch conditions, JAL, JALR, ALU instructions, and U-type instructions are compared.
- Load/store instructions are executed against the testbench's 1 KiB data-memory window mapped at 0x80000000. Sail and the DUT are compared for effective byte address, read/write masks, read/write data, and loaded destination result. The current directed program touches three words at offsets 0x40, 0x44, and 0x48; it does not validate the full 64 KiB TestRIG memory region.

For every compared instruction, the script checks:
- instruction word and trap flag;
- destination register address and 32-bit write value where applicable;
- PC before and after execution.

The Sail DII model starts at `0x80000000`, whereas both DUT testbenches start at zero. The checker compares each PC stream against the corresponding DUT PC plus this documented DII origin. AUIPC, JAL, JALR, and ADD/ADDI results that inherit the PC-origin offset are normalized with explicit register-taint tracking; this prevents a PC-relative intermediate value from being mistaken for a DUT arithmetic mismatch.

The DII v1 response is 704 bits (88 bytes). The client sends 64-bit little-endian instruction packets with command value 1, then decodes the documented v1 fields: instruction, trap, rd address/value, and PC read/write data. It intentionally does not use `rvfi_order`: inspection of the pinned 0.13.1 Sail DII sources shows that the packet is zero-initialized and this field is not populated by the current v1 DII path. Pairing therefore uses the deterministic replay position and PC checks.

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
- load/store data, masks, memory ordering, or initialized data-memory state (memory instructions are currently NOP-substituted in the Sail replay);
- CSR values, privilege transitions, synchronous exceptions, or interrupts;
- arbitrary/random programs or the complete 53-instruction project profile;
- the complete architectural state after arbitrary sequences.

It also does not integrate the external TestRIG test generator or ACT4. Sail's
RVFI-DII socket is used directly as the independent instruction-execution
oracle for this first slice. TestRIG/ACT4 require additional DUT configuration,
memory-map, test termination, and environment work; passing this job is not
ACT certification.

## Next extension gates

1. Expand the current three-word memory test to the full 64 KiB TestRIG memory region and add additional boundary, alignment, and randomized memory tests.
2. Add CSR and trap programs only after matching Sail's privilege/CSR reset configuration to the core's intentionally restricted machine-mode model.
3. Introduce seeded random instruction sequences after the memory and CSR adapters are stable.
4. Implement a DUT-side DII transport/reset wrapper before attempting the external TestRIG vengine.
5. Evaluate ACT4 candidate tests individually; do not call a selected subset a certification run.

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


## Extended RV32I control-flow differential — passed
CI run [47029684535](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47029684535) passed all five jobs. Sail matched the 61-event extended trace for ALU operations, all six branch conditions, JAL, JALR, and U-type PC-relative behavior. The testbench trace monitor checks the DUT's actual control-flow transitions. Load/store instructions in this replay are NOP-substituted; no memory semantics are claimed.


## Byte-lane memory differential — passed
CI run [47030494094](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47030494094) passed all five jobs. The extended trace now places its test data at 0x80000040, 0x80000044, and 0x80000048 inside the Sail/TestRIG RAM address window. Sail and the DUT matched byte-addressed memory addresses, read/write masks, read/write data, destination values for loads, and the normalization from the DUT's aligned 32-bit bus/strobes to the RVFI-DII byte-addressed access representation.

The DUT testbench memory is still only 1 KiB, and this is a directed three-word window—not validation of a complete 64 KiB memory or memory ordering.
