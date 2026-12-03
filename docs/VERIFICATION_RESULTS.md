# Verification results — hardening pass 1

**Tested branch:** `hardening/rv32im-zicsr-v1`  
**Latest evidence:** [GitHub Actions run 47013182185](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47013182185)

## Results

| Verification item | Result | Evidence |
|---|---:|---|
| SystemVerilog compile + directed smoke | PASS | `tb/tb_top.sv` |
| RV32I register-ALU differential | PASS | 800 results, 80 operand pairs |
| RV32M differential | PASS | 640 results, 80 operand pairs |
| Extended RV32I instruction coverage | PASS | `tb/tb_rv32i_extended.sv` |
| CSR/trap/MRET/interrupt tests | PASS | `tb/tb_trap_csr.sv` |
| Verilator strict lint | PASS | `-Wall`, no RTL warnings |

The 80 operand pairs in each arithmetic suite include 16 directed edge-case pairs and 64 seeded-random pairs. The 53 selected instruction mnemonics have directed execution coverage across the testbenches; this is not equivalent to exhaustive encoding or architectural compliance testing.

## Important issues found and corrected during hardening
1. CSR read-only detection used the wrong address bits, incorrectly classifying writable machine CSRs. It now uses CSR address bits [11:10].
2. MPP handling did not match a machine-only implementation. Reset, CSR writes, trap entry, and MRET now keep MPP in Machine mode.
3. External interrupt input was previously used directly. A two-stage synchronizer is now included, and the interrupt test checks its latency and vectored entry.
4. Verilator identified width and naming warnings. Those were corrected, and the CI lint step now treats warnings as failures.

## Remaining limitations
- Icarus still reports sensitivity notices for `@*` blocks that read unpacked arrays. The compile and simulation pass; Verilator lint is clean.
- No official RISC-V architectural test-suite pass or formal proof has been run.
- Randomized memory, branch, CSR, and exception sequence coverage is still incomplete.
- No FPGA device has been selected, so Quartus synthesis, fitter, TimeQuest timing, resource use, and board tests remain unverified.
- The single-cycle combinational multiply/divide path may limit clock frequency; this requires device-specific timing evidence.

## Acceptance status
**Prototype hardening: passing current automated gates. Final processor acceptance: not yet achieved.** Keep the pull request in draft until the remaining verification and FPGA gates are completed.
