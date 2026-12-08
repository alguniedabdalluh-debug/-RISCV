> **Historical verification evidence:** The 53-encoding corpus assertion mentioned in older CI sections below belongs to the pre-FENCE ISA snapshot and the exact old SHA/run cited. The current instruction matrix has 54 entries (40 RV32I incl. FENCE + 8 RV32M + 6 Zicsr). Current scope and acceptance limits are in `ISA_BASELINE.md` and `IMPLEMENTATION_STATUS.md`. Sail/DII results remain bounded-trace comparisons, not ACT certification or full-core formal proof.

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
- The CI job checks the exact simulator version, that the configured ISA string contains RV32IM and Zicsr, and that compressed extensions are disabled.
  This is a minimum consistency check, not an assertion that all other Sail
  extensions are disabled. In run #441 the emitted ISA string also advertised
  A/F/D/V and additional Z/S extensions; the generated stream only exercises
  the selected RV32I/RV32M/Zicsr operations and listed synchronous trap cases.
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
control-flow/CSR/RV32M scenarios, 512 seeded-random ALU/M instructions across four fixed seeds, and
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



## Direct DUT/Sail tandem stress — passed

The direct tandem checker reads the 19-word FPGA demo HEX image and appends
a deterministic coverage stream. GitHub Actions run
[#441](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47154434104),
RTL/test commit `f9d7ffbb97cafb65e41f42229a048a2d7d50b9ac`, passed all seven jobs.
Its `dii-tandem-reference` job reported:

- **441 directly injected instruction events** matched between the DUT and
  Sail 0.13.1.
- The stream includes the 19-word firmware, 19 directed RV32I R/I ALU
  operations (all ten selected register-register ALU operations and all nine
  selected immediate ALU operations), all eight RV32M operations, signed
  overflow/divide-by-zero cases, all six Zicsr operations, all six branch
  conditions in taken and not-taken cases, JAL/JALR, LUI/AUIPC, 512 seeded
  pseudo-random ALU/M operations across four fixed seeds, and 64 store/load round trips.
- The 64 memory round trips cover all 16 pages and both halves of the 64 KiB
  DII memory window. Each transaction writes a guaranteed non-zero pattern to
  a unique word, with SB stores covering byte lanes 0..3, SH stores covering
  halfword lanes 0 and 2, and SW stores word-aligned data. Matching loads
  include LB/LBU, LH/LHU and LW. Effective offsets remain in the signed 12-bit
  immediate range and satisfy the access-size alignment.
- Four Sail-comparable synchronous trap scenarios execute and return through
  MRET: instruction-address-misaligned control flow, illegal instruction,
  EBREAK and ECALL from M-mode. The direct DII endpoint does not inject
  asynchronous interrupts, so its RVFI-DII `intr` flag remains zero.
- Data-address-misaligned accesses are intentionally tested in the local
  `tb_trap_csr.sv` regression rather than the Sail tandem stream. Sail's
  default execution environment permits misaligned scalar memory accesses;
  the DUT deliberately raises address-misaligned exceptions. The tandem
  comparison does not label this configurable execution-environment behavior
  as an implementation bug.
- The DII stream uses seed `0x0D11C0DE`. Sail is configured with the compressed
  extensions disabled (`Zca/Zcf/Zcd` disabled), so both sides use 32-bit
  instruction alignment (`IALIGN=32`). The script checks this condition before
  starting the tandem run. Sail's emitted ISA string also advertises additional
  model extensions beyond this core's selected profile; the stream does not
  claim to test those additional extensions.
- A separate **138-instruction EndOfTrace probe** verifies restart of PC and
  DII event order, reset of GPRs and `mscratch`, zeroed first/middle/final
  firmware RAM words, and all 64 distinct words written by the preceding DII
  memory stress. Every one of those 64 addresses is loaded after reset and
  compared with zero; the final RAM word includes `0x8000FFFC`.

The follow-up verification branch strengthens the 64 memory round trips: each
store now uses a different deterministic, non-zero 32-bit payload generated
from the same fixed seed. The payload is materialized with an LUI+ADDI pair,
then compared through the direct Sail/DUT memory packet fields. The generator
asserts that all 64 payloads are unique and non-zero. The reset probe continues
to read every written word and require zero after EndOfTrace. This change is
verification-only and does not modify the synthesizable processor RTL.

The run also passed Icarus simulation and independent reference checks,
Verilator lint and Booth tests, FPGA demo simulation, Yosys structural checks,
the CSA invariant proof, and the original Sail trace-replay job. This remains
a bounded deterministic verification campaign, not exhaustive state-space
proof, external TestRIG vengine execution, or official RISC-V ACT
certification.


## Current expanded direct DUT/Sail tandem — passed

GitHub Actions [run #47869449123](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47869449123), exact PR #12 head `df7508073bdb5c285a3704c8b8209915a65ad85c`, passed all seven workflow jobs. The run also passed the direct corpus assertion that all 53 selected instruction encodings in that historical pre-FENCE snapshot are present in the generated comparison stream, with MRET treated separately. The direct Sail 0.13.1/DUT campaign reported:

- **26,238 directly injected instructions** matched packet-by-packet between DUT and Sail.
- **512 deterministic randomized ALU/M instructions** across four fixed seeds: `0x0D11C0DE`, `0xA11CE001`, `0x5EED1234`, and `0xC001D00D`.
- **2,048 deterministic operand pairs** each exercised all six conditional-branch instructions, for 12,288 branch instructions total. The run recorded both taken and not-taken outcomes for every condition. Directed negative JAL/branch offsets and JALR bit-zero clearing were also included.
- **1,024 unique memory word addresses** and 1,024 distinct non-zero 32-bit payloads across all 16 pages and both halves of the 64 KiB memory. The stream covers SB lanes 0..3, SH lanes 0/2, SB/SH/SW and LB/LBU/LH/LHU/LW.
- A **2,058-instruction EndOfTrace reset probe** reread every one of the 1,024 written words and required zero after reset, in addition to PC/order, GPR and CSR reset checks.
- Four synchronous trap/MRET scenarios remain in the Sail comparison. Asynchronous interrupt injection is not implemented in the DII endpoint; MEIE and global MIE masking are verified by the separate local interrupt regression.

This is a substantially broader deterministic differential campaign, but it is still bounded testing rather than exhaustive execution of all 32-bit encodings or a formal proof of the complete core. The external TestRIG vengine and official RISC-V ACT certification have not been run.

## Decoder known-state fuzz — passed

The same exact-head CI run compiled and executed `tb_decode_random_known.sv` for **10,000 deterministic random 32-bit instruction words**. It checks that monitored decode, control, data, address and trap signals remain known; all 32 GPRs and machine CSR/counter/synchronizer state remain known; x0 remains zero; and faulting/illegal instructions do not generate register, CSR or memory write side effects. This is bounded random decode fuzz, not exhaustive coverage of the 2^32 possible encodings or every X-injection scenario.

## Decoder known-state fuzz — passed

The same exact-head run compiled and executed `tb_decode_random_known.sv` over **10,000 deterministic random 32-bit instruction words**. Monitored decode/control/data/address/trap signals, GPRs and machine state remained known; x0 remained zero; illegal/faulting instructions generated no register, CSR or memory write side effects. This is bounded random fuzz, not exhaustive enumeration of all 2^32 encodings or all injected-X scenarios.

## Current full-core arithmetic stress — passed

The same exact-head CI run also passed two new processor-level self-checking Icarus regressions:

- `tb_alu_full_random.sv`: **190,000 results**, 10,000 vectors for each of ten R-type and nine I-type ALU operations.
- `tb_m_extension_full_random.sv`: **100,000 results**, 12,500 operand pairs through all eight RV32M operations (12,500 results per operation).

The scoreboards compare the core's combinational destination/result before the active-edge commit, reject unexpected traps, and require every expected result to be observed. The standalone Booth unit additionally passed 401,024 signedness comparisons. The full-core campaigns are seeded and reproducible; they do not exhaust every possible operand pair.
