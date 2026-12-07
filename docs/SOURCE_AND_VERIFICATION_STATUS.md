# Source and verification status — 2026-12-07

## Accepted project baseline
The project specification is a 32-bit single-cycle RISC-V core with exactly 53 supported instructions: 39 selected RV32I, 8 RV32M, and 6 Zicsr. MRET is a separate privileged-control instruction and is excluded from that count. SystemVerilog is the active RTL language. The target FPGA board has not yet been selected.

## Sources and implementation layers
- The original student Quartus archive is retained as source material. Its integrated design is multi-cycle and must not be confused with the current single-cycle target.
- The approved single-cycle reference package contains architecture documents, a 53-row instruction matrix, and a validation matrix.
- The repository main branch now contains an initial single-cycle SystemVerilog core, a directed self-checking smoke testbench, a GitHub Actions workflow, and GTKWave setup.
- The 192-entry source register inventories the supplied technical/reference archive and classifies educational HDL, CPU/memory material, official RISC-V specifications, labs, and examples. Educational material is not automatically synthesizable project RTL.

## Verification evidence
GitHub Actions run 86 on main commit `9cfff39a7d4c477d744e55bb576aaa1d6ed61d39` completed successfully on 2026-12-03:
- Icarus Verilog job completed compile and execution of the committed smoke test.
- Verilator lint job completed successfully with `-Wno-fatal`.
This supports a smoke-test pass and a successful lint job for that exact revision. It does not prove full 53-instruction coverage, exhaustive corner cases, or absence of every warning.

## Not yet demonstrated
- Complete self-checking coverage for all 53 instructions.
- Exhaustive CSR/exception/MRET/interrupt policy verification.
- Independent randomized architectural differential regression.
- Quartus synthesis, Fitter, timing closure, or resource reports.
- Programming/testing on an FPGA board.

Use `IMPLEMENTATION_STATUS.md` as the current status document. Older dated audits remain historical snapshots of the state at their own inspection date.
