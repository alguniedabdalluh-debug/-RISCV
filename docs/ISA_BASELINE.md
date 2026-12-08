# RISC-V ISA baseline and conformance boundaries

**Specification snapshot selected for this project:** RISC-V Ratified Specifications Library **v20260120** (rechecked 7 December 2026; the official library homepage still identifies v20260120 as its current ratified Unprivileged and Privileged volumes).

## Normative references

- Volume I — Unprivileged Architecture, release v20260120: https://docs.riscv.org/reference/isa/v20260120/unpriv/unpriv-index.html
- Volume II — Privileged Architecture, release v20260120, Machine ISA 1.13: https://docs.riscv.org/reference/isa/v20260120/priv/priv-index.html
- The v20260120 privileged-library preface lists Machine ISA 1.13 as ratified and records no Machine ISA semantic change relative to v20250508; the release adds the Svrsw60t59b extension. This project does not implement that or the other unrelated supervisor/hypervisor extensions.

A later v20260915 Unprivileged manual is visible from third-party hosted RISC-V specification mirrors as an **Intermediate Release**, not a new ratified-library baseline. The official Ratified Specifications Library homepage continues to show v20260120 for both volumes at the 7 December 2026 recheck. Do not silently replace the pinned ratified baseline with an intermediate rendering.

The exact module versions used for the active baseline are RV32I 2.1, M 2.0, and Zicsr 2.0 (ratified). The privilege baseline is Machine ISA 1.13. The selected profile is a deliberately bounded implementation, not a full implementation of every extension listed in the full manual.

## Official-form RV32IM completion note — 2026-12-08

The approved project form requires the **base integer instruction set in full** as part of RV32IM. The current implementation profile is narrower:

- 39 selected RV32I instructions; **FENCE is excluded** from the matrix.
- Eight RV32M instructions are listed.
- Six Zicsr instructions are listed for the machine-mode CSR/trap implementation.
- MRET is additional machine-control behavior.

Therefore the present 53-row matrix is a development profile, not completion of the full RV32I base required by the form. Do not label it fully compliant RV32IM. FENCE must be legally decoded and its architectural ordering semantics honored and tested before full RV32I claims are made. Because this is a single-cycle in-order design, a no-extra-state implementation may be possible only if it preserves the required memory/I/O ordering; this must be justified in the RTL and tests, not assumed.

FENCE.I is an instruction from Zifencei and is separate from the base RV32I FENCE requirement. The form does not by itself require FENCE.I.

## Current development instruction profile (not yet full-form completion)

- 39 selected RV32I instructions, excluding FENCE.
- Eight RV32M instructions: MUL, MULH, MULHSU, MULHU, DIV, DIVU, REM, REMU.
- Six Zicsr instructions: CSRRW, CSRRS, CSRRC, CSRRWI, CSRRSI, CSRRCI.
- Total counted profile: 53 instructions.
- MRET is an additional machine-privileged return instruction and is not counted in the 53.
- FENCE.I belongs to Zifencei and is also outside this baseline.
- The design does not claim complete unmodified RV32I/RV32IM compliance, Zicntr compliance, Zifencei compliance, or RISC-V Architectural Certification.

## Implemented machine-mode CSR policy

The current machine-only core exposes the following supported CSR groups:

- `mstatus`, `mie`, `mtvec`, `mscratch`, `mepc`, `mcause`, and `mtval`.
- `mip` read view: MEIP (bit 11) reflects the synchronized external interrupt input. MEIP is read-only and hardware-driven; writes to the CSR are accepted but have no effect on the read-only fields. Unimplemented pending bits read as zero.
- Machine identification: `misa`, `mvendorid`, `marchid`, `mimpid`, and `mhartid` are readable. This implementation returns zero for these values. The all-zero `misa` response is the permitted “misa not implemented” indication; software must not infer extension availability from the zero response.
- Machine configuration pointer: `mconfigptr` (`0xF15`) is read-only and returns zero because this platform-independent design publishes no configuration data structure.
- Writable machine counters: `mcycle/mcycleh` at `0xB00/0xB80` and `minstret/minstreth` at `0xB02/0xB82`. They are 64-bit counters accessed as 32-bit halves on RV32.
- Read-only user counter aliases: `cycle/cycleh/instret/instreth` at `0xC00/0xC80/0xC02/0xC82`. Their existence here does not constitute a claim of full Zicntr support; the `time` counter and user/supervisor privilege controls are outside this project baseline.

CSR operation rules that are explicitly tested:

1. CSRRS/CSRRC suppress writes only when the encoded rs1 register is x0; a nonzero source-register index whose value happens to be zero still constitutes a write attempt.
2. CSRRSI/CSRRCI suppress writes only when zimm is zero.
3. CSRRW/CSRRWI always request a write, including when the source is x0/zimm zero.
4. Writes to address-encoded read-only CSRs trap when write intent is present. Read-only fields inside a read/write CSR such as MIP ignore software writes without making the entire CSR illegal.
5. Explicit machine-counter writes take effect after the writing instruction otherwise completes and therefore take priority over the corresponding same-edge automatic counter update.

## Privilege and platform limits

- Only Machine mode is implemented. S/U privilege modes, their delegation and counter-access controls, virtual memory, PMP, timer MMIO, software interrupts, and supervisor interrupt sources are not claimed.
- The sole external interrupt source in this platform is MEIP; it is synchronized internally and is not injected by the simulation-only DII endpoint.
- The core assumes 32-bit fixed-length instructions (IALIGN=32); compressed instructions are not supported.
- The single-cycle memory interface requires combinational instruction/data read paths. Whether the selected FPGA maps these memories efficiently to embedded RAM is a device-specific synthesis question.
- No board/device is selected. Pin assignments, I/O standards, clock constraints, Quartus fitter results, TimeQuest timing closure, bitstream generation, and physical board validation remain open.

## Verification interpretation

Passing Icarus/Verilator simulations, Sail tandem checks, Yosys structural checks, or a limited formal invariant establishes only the tested behavior and configuration. These results do not by themselves constitute full ISA compliance, formal equivalence of the entire processor, external TestRIG vengine completion, ACT certification, FPGA timing closure, or physical-hardware validation.
