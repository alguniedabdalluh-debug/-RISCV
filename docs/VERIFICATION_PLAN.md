# Verification plan

1. Compile/elaborate all RTL and testbench files with a SystemVerilog-2012 simulator.
2. Directed tests for every supported instruction and encoding, including legal/illegal shift encodings.
3. Differential arithmetic tests for all eight M-extension operations, including divide-by-zero and signed overflow.
4. Memory lane tests for LB/LH/LW/LBU/LHU and SB/SH/SW, with alignment traps and byte preservation.
5. All six branch conditions, taken/not-taken, JAL/JALR links and target alignment.
6. Six Zicsr operations, read-only/unsupported CSR access, ECALL/EBREAK/illegal/misalignment, MRET and interrupt entry/return.
7. Seeded random tests against an independent reference model.
8. Lint and synthesis checks; inspect warnings, inferred latches, critical paths and resource estimates.
9. After FPGA selection: Quartus Analysis & Synthesis, Fitter, TimeQuest, pin assignments and board bring-up.

A smoke test is not complete ISA compliance. Passing simulation does not establish timing closure or physical FPGA operation.
