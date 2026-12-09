# RV32IM / Zicsr ISA Baseline — 8 December 2026

## 1. Authoritative selected matrix

The repository source-of-truth is `docs/INSTRUCTION_MATRIX_54.csv`, mirrored at `مشروع RISC/مصفوفة_التعليمات_54.csv`. The integrity workflow checks 54 unique entries with exact group counts:

| Group | Count | Scope |
|---|---:|---|
| RV32I | 40 | Base integer instructions represented by the current project matrix |
| RV32M | 8 | All multiply/divide/remainder operations |
| Zicsr | 6 | Register and immediate CSR access operations |
| **Total** | **54** | MRET is documented separately and is not part of the 54-row count |

### RV32I (40)
- R-type: `ADD SUB SLL SLT SLTU XOR SRL SRA OR AND`
- I-ALU: `ADDI SLTI SLTIU XORI ORI ANDI SLLI SRLI SRAI`
- Loads: `LB LH LW LBU LHU`
- Stores: `SB SH SW`
- Branches: `BEQ BNE BLT BGE BLTU BGEU`
- Jumps: `JAL JALR`
- Upper immediate: `LUI AUIPC`
- System exceptions: `ECALL EBREAK`
- Memory ordering: `FENCE`

### RV32M (8)
`MUL MULH MULHSU MULHU DIV DIVU REM REMU`

### Zicsr (6)
`CSRRW CSRRS CSRRC CSRRWI CSRRSI CSRRCI`

### Separately supported control/privileged behavior
- `MRET` is used to return from Machine-mode trap/interrupt handlers and is not included in the 54 counted instruction rows.
- Machine CSR behavior includes the project’s implemented Machine-mode trap, interrupt, counter and permission paths.
- `FENCE.I` is not included: it belongs to Zifencei, which is outside the declared baseline. The dedicated FENCE regression expects unsupported FENCE.I to raise illegal-instruction trap.

## 2. FENCE semantic decision

`FENCE` was previously absent from the selected 39-RV32I subset. It has now been added to the decoder/execute path and to the instruction matrix, with `tb/tb_fence.sv`. For the current in-order single-cycle implementation, it is implemented as a conservative global ordering point. This simplification relies on the current architectural model having:
- no data cache,
- no store buffer,
- no outstanding/reordered memory transactions,
- no out-of-order execution or memory queue,
- synchronous single-instruction commit of RAM/MMIO effects.

If these assumptions change (pipelining, caching, posted writes, DMA-visible buffers or multiple outstanding transactions), FENCE must be revisited with the new memory model. This is not a substitute for implementing FENCE.I.

The dedicated test covers SW/FENCE/LW ordering observation, FENCE.TSO, reserved fm/pred/succ encodings, ignored rs1/rd fields, absence of GPR/CSR/store side effects, and FENCE.I illegal-instruction handling. CI #712 Icarus log states:

`PASS FENCE: global ordering point, FENCE.TSO, reserved encodings, ignored rs1/rd, no side effects, and FENCE.I illegal without Zifencei`

## 3. Verification interpretation

The current matrix has 54 unique instruction rows, but row count alone does not certify all architectural behavior. Evidence comes from directed instruction tests, bounded differential/random tests, the DII/Sail reference jobs and trap/CSR regressions. The workflow does not claim RISC-V ACT certification or exhaustive testing of every possible operand combination.

Relevant evidence on the latest audited head:
- CI #712, SHA `285795d3a08d552b491615224ece41e24faffa61`: seven jobs passed.
- Icarus logs explicitly include FENCE, UART unit, and RV32 MMIO/I²C end-to-end PASS messages.
- Formal CSA job is limited to the sum-preservation invariant of the Booth compressor tree; it does not prove Booth recoding or the complete multiplier/core.
- DII/Sail comparisons cover the test traces supplied to those jobs, not the complete architectural state space.

## 4. Maintenance rule

Whenever an instruction is added, removed or changes semantics:
1. update RTL and a dedicated self-checking regression;
2. update `docs/INSTRUCTION_MATRIX_54.csv` and its Arabic-library copy if the count changes;
3. update any matrix/count guards;
4. run the complete CI workflow;
5. record exact SHA, run URL, and PASS/FAIL logs;
6. do not relabel unsupported extensions as supported.

The 54-instruction baseline belongs only to the 32-bit RISC-V graduation project. It must never be mixed with the independent 16-bit, 14-instruction CPU project.


## 5. Latest exact-head verification — CI #800 (9 December 2026)

[CI #800](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48382234441) passed 7/7 on exact head `98a3fa941a988ce31aee968a8a981aa656556552`. The ISA guard again confirmed exactly 54 entries: 40 RV32I including FENCE, eight RV32M and six Zicsr. Icarus completed all 77 workflow steps, including the trap/CSR/FENCE regressions and the full peripheral/software integration. This is regression evidence, not ACT certification or an exhaustive formal proof.
