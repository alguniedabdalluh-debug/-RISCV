# Sail RVFI-DII differential-check integration

## Purpose

This document describes two separate Sail/RVFI-DII verification paths.
Both use the pinned Sail RISC-V **0.13.1** simulator, but they exercise the
processor at different integration levels:

1. `scripts/sail_rvfi_dii_check.py` replays retirement traces already captured
   by the Icarus testbenches. This is a trace-oracle check.
2. `scripts/dii_tandem_check.py` sends each instruction to both Sail and a
   Verilator-built DUT-side DII endpoint. Each endpoint executes the injected
   instruction and returns its own 88-byte execution packet over TCP. This is
   a direct DUT/Sail tandem comparison.

The second path is a repository-owned DII simulation adapter. It is useful
evidence of direct instruction injection, execution-packet generation, memory
mapping, and reset behavior. It is **not** a claim that the upstream TestRIG
vengine or official RISC-V ACT certification has been run.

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

Both paths are **bounded verification**, not full-core equivalence.

The trace-replay path compares captured DUT retirement information with Sail.
In that path, the original `tb_top` memory events are deliberately replaced
with NOP fillers to preserve instruction positions; the extended trace path
performs separate directed memory comparisons.

The direct tandem path additionally compares DUT and Sail execution packets,
DUT source-register values against a Sail-result-based register scoreboard,
all compared PC transitions, trap/halt/interrupt packet flags, and memory
address/data/mask fields. The current deterministic program includes directed
control-flow/CSR/RV32M scenarios, 128 seeded-random ALU/M instructions, and
64 load/store round trips spread across all 16 pages and both halves of the
64 KiB DII RAM.

Neither path proves:
- all possible 32-bit instruction encodings or every state transition;
- a complete independent full-core architectural state comparison after
  arbitrary programs;
- complete interrupt, synchronous-trap, or privilege-transition equivalence;
- memory ordering under multiple outstanding transactions (the DUT is
  single-cycle and has no such bus);
- conformance of the external TestRIG vengine or official RISC-V ACT suite;
- Quartus device fitting, timing closure, or physical FPGA operation.

The DII endpoint is simulation-only and is intentionally separate from the
synthesizable FPGA demo top.

## Next extension gates

1. Add an explicit direct-DII exception/interrupt campaign, including trap cause/value checks and MRET return behavior; keep synchronous exceptions distinct from interrupts in the packet adapter.
2. Strengthen randomized ALU/M and memory sequences with additional seeds and instruction-class coverage reports.
3. Verify all DII packet fields against the RVFI-DII specification, including reset/order semantics, and add protocol-level negative tests for malformed commands and disconnected clients.
4. Integrate the upstream TestRIG vengine only after its exact environment/configuration requirements are satisfied.
5. Evaluate RISC-V ACT candidate tests individually; do not call a selected subset a certification run.

## Reference protocol sources

- [Sail RISC-V RVFI-DII v1 packet definition](https://github.com/riscv/sail-riscv/blob/0.13.1/model/core/rvfi_dii_v1.sail)
- [Sail RISC-V RVFI-DII socket handler](https://github.com/riscv/sail-riscv/blob/0.13.1/c_emulator/rvfi_dii.cpp)
- [Sail RISC-V command-line options](https://github.com/riscv/sail-riscv/blob/0.13.1/c_emulator/cli_options.cpp)
- [RISC-V Formal Interface specification](https://github.com/YosysHQ/riscv-formal/blob/main/docs/source/rvfi.rst)
- [RISC-V ACT4 framework requirements](https://github.com/riscv/riscv-arch-test)


## Latest smoke-trace extension — passed
CI run [47029298885](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47029298885) passed the expanded `tb_top` replay. Sail processed 34 DII packets: the first 23 actual arithmetic instructions, seven NOP fillers replacing DUT memory events 23..29, then the taken BEQ, branch target ADDI, LUI, and AUIPC. All compared DUT instruction/result/PC fields matched. The memory events are explicitly not claimed as checked.


## DUT-side DII endpoint (implemented; external vengine not yet run)

The upstream [TestRIG README](https://github.com/CTSRD-CHERI/TestRIG) describes a vengine that sends DII instruction streams to both a model and an implementation, then compares their returned execution traces. Its [RVFI-DII specification](https://github.com/CTSRD-CHERI/TestRIG/blob/master/RVFI-DII.md) imposes implementation-side requirements that this repository does not yet meet:

- consume instructions directly from the DII socket rather than fetching them from the normal instruction memory;
- return the execution packet over the same socket;
- reset GPRs, CSRs, memory, and PC on each `EndOfTrace` command;
- use the expected 64 KiB memory region at `0x80000000`.

The repository now contains a simulation-only endpoint in
`rtl/rv32_dii_endpoint_top.sv`, a Verilator TCP server in
`sim/dii/rv32_dii_server.cpp`, and the tandem driver
`scripts/dii_tandem_check.py`. The core is configured with reset PC
`0x80000000`; the endpoint consumes each injected instruction directly,
returns an 88-byte DII v1 execution packet, and provides a 64 KiB data memory
at `0x80000000..0x8000FFFF`.

The endpoint's EndOfTrace handler resets core state and clears the complete
16K-word data array. The tandem checker independently probes the first and
last RAM words after reset, verifies a writable CSR and source GPR reset, and
checks the execution PC/order restart. Sail 0.13.1 is restarted for this probe
because its current DII reset-vector behavior differs from the endpoint's
TestRIG-style reset base.

This is a direct instruction-injection endpoint, but it is still a project-
specific adapter. The external TestRIG vengine, its configuration files, and
official ACT certification have not been executed.


## Extended RV32I control-flow differential — passed
CI run [47029684535](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47029684535) passed all five jobs. Sail matched the 61-event extended trace for ALU operations, all six branch conditions, JAL, JALR, and U-type PC-relative behavior. The testbench trace monitor checks the DUT's actual control-flow transitions. Load/store instructions in this replay are NOP-substituted; no memory semantics are claimed.


## Byte-lane memory differential — passed
CI run [47030494094](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47030494094) passed all five jobs. The extended trace now places its test data at 0x80000040, 0x80000044, and 0x80000048 inside the Sail/TestRIG RAM address window. Sail and the DUT matched byte-addressed memory addresses, read/write masks, read/write data, destination values for loads, and the normalization from the DUT's aligned 32-bit bus/strobes to the RVFI-DII byte-addressed access representation.

The DUT testbench memory is still only 1 KiB, and this is a directed three-word window—not validation of a complete 64 KiB memory or memory ordering.



## Direct DUT/Sail tandem stress — passed on the tested commit

The direct tandem checker reads the 19-word FPGA demo HEX image and appends
additional deterministic instruction streams. On commit
`502aaad4dac7890704267ea1e7ea78114162e285`, the DII CI job reported:

- 397 directly injected RV32IM/Zicsr instructions matched between the DUT and
  Sail 0.13.1.
- The stream includes the 19 firmware words, all eight RV32M operations,
  signed-overflow/divide-by-zero cases, all six Zicsr operations, all six
  branch conditions in taken and not-taken forms, JAL/JALR, LUI/AUIPC,
  128 deterministic pseudo-random register-ALU/M instructions, and 64
  store/load round trips.
- The 64 memory round trips are distributed over all 16 pages and both halves
  of the 64 KiB RAM. Each transaction performs a page-base LUI, a store
  (SB/SH/SW), and a matching signed/unsigned load where applicable.
- The random stream seed is `0x0D11C0DE`. Memory offsets are constrained to
  the signed 12-bit immediate range and stores are aligned to their access
  size.
- A separate EndOfTrace probe matched five instructions and checked reset of
  PC, GPR, CSR, and the first RAM word.

The subsequent reset-probe enhancement additionally checks the final RAM word
at `0x8000FFFC`; its result must be taken from the corresponding newer CI run
before it is described as passed. This is a bounded deterministic test, not
exhaustive random verification or official TestRIG/ACT certification.
