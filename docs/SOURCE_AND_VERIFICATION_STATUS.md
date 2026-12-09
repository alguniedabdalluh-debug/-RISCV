# الحالة الحالية المعتمدة — 9 ديسمبر 2026

**التحديث الحاكم — CI #800، 9 ديسمبر 2026:** الرأس المختبر `98a3fa941a988ce31aee968a8a981aa656556552` اجتاز الوظائف السبع كلها (7/7) في [تشغيل GitHub Actions 48382234441](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48382234441). وظيفة Icarus أكملت خطواتها الـ77 دون إخفاق. فحص المكتبة تحقق من 13 ملفاً مطلوباً و54 تعليمة و117 صف تحقق، مع تطابق نسختي CSV وسلامة روابط README.

**ما تم إثباته على الرأس المختبر:**
- RV32IM/CSR/Trap/FENCE والعمليات RV32M، مع اختبار أولوية fetch-fault على MEI وجميع اختبارات الكتابة المقصودة إلى CSR.
- UART مستقل 8N1، واختبار IRQ_EN: كتابة 0xF8 إلى البتات المحجوزة ثم التأكد من قراءة صفر وعدم وجود IRQ، ثم قراءة 0x07 للبتات الثلاثة المسموحة.
- UART polling، وتزامن external/I²C/UART RX، وبرنامج C مترجم بـGNU RISC-V GCC يخدم RX وTX_DONE وأخطاء UART عبر Machine ISR.
- I²C: START/Repeated START/STOP وACK/NACK وClock Stretching والمهلة وW1C وmid-byte reset وحساب divider، مع احتجاز SDA في حالتي Repeated START وSTOP.
- GCC bare-metal: G1 arithmetic/UART، وG2 I²C sensor-BFM/DONE ISR/MRET، وG3 UART interrupt ISR.
- PC-control: 14 اختبار Python (9 FakeSerial/Client + 5 protocol)، بناء firmware بـGNU RISC-V GCC، ثم CPU/UART/I²C end-to-end مع READ_REG=0x5A وWRITE_REG=0xC3 وACK/STOP، واستعادة parser بعد إطار مبتور.
- Verilator strict lint، وYosys structural، وFormal Booth CSA invariant، وDII/Sail RVFI-DII، وFPGA demo simulation.

**حدود الإثبات:** نتائج Icarus وGCC تستخدم RTL simulation وBFMs؛ لا تثبت وصلة USB-to-UART حقيقية أو حساساً مادياً أو برمجة لوحة FPGA. لم يثبت Quartus Fitter أو TimeQuest أو SOF أو قياساً كهربائياً. لا يثبت Formal CSA صحة المعالج كاملة. PR #17 يبقى Draft/Open/Not merged وعلى base `feature/mmio-i2c-controller`.

---

# Source and verification status — current audited snapshot
**Updated:** 8 December 2026  
**Branch:** `audit/engineering-audit-2026-12-08`  
**Latest exact-head CI #735:** PR head `b885156d42ad8f397b3326707949beabf37e46b0` — 7/7 jobs PASS; run ID `48007225836`  
**Latest RTL status:** no executable RTL changes after CI #728; subsequent edits changed comments/documentation only. CI #735 reran all RTL checks successfully on exact head `b885156d42ad8f397b3326707949beabf37e46b0`.  
**Latest exact-head CI #735:** [7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48007225836)  
**Previous full CI #718:** [7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47996657132)  
**PR #17:** Draft/Open/Not merged; base `feature/mmio-i2c-controller`, not `main`.

> This file supersedes older status snapshots below. The independent 16-bit CPU with 14 instructions is not this project and must not be combined with its source or verification evidence.

## Current status at a glance

- Core: 32-bit single-cycle SystemVerilog RTL, RV32I + RV32M + Zicsr, Machine-mode trap/interrupt paths.
- Current instruction matrix: 54 entries = 40 RV32I (including FENCE) + 8 RV32M + 6 Zicsr. MRET additional/outside the count; FENCE.I unsupported.
- I²C: CPU↔MMIO↔I²C↔sensor-BFM transaction and IRQ/W1C/MRET integration pass in digital simulation.
- UART: standalone 8N1 peripheral test passes; CPU-driven polling integration sends `0xA5` and receives `0x3C` through the real top-level MMIO path in CI #719; UART ISR and simultaneous IRQ arbitration remain open.
- PC host interface: not implemented; meaning/protocol must be clarified with supervisor.
- Bare-metal C/RISC-V GCC application: not implemented; the 66-word I²C hex image is purpose-built and not GCC-generated C.
- FPGA board/physical sensor: optional per registration form; no Quartus fit, TimeQuest, SOF or physical board/sensor test claimed.

## Exact latest CI evidence

Run #719 for PR #17 (merge-test commit `da7fb978ad7861425690f9589f5cb18b4a420bef`, PR head `79faa291f2d4cb5774931efcc48ee1665e6a0a60`) succeeded 7/7:
1. `yosys-structural-check`
2. `verilator-lint`
3. `dii-tandem-reference`
4. `fpga-demo-system`
5. `iverilog-simulation`
6. `formal-csa-invariant`
7. `sail-rvfi-dii-reference`

Icarus log contains PASS lines for:
- FENCE global ordering point/FENCE.TSO/reserved encodings/FENCE.I illegal.
- UART MMIO 8N1 TX/RX/LSB-first/read-to-clear/overrun/framing/glitch/TX busy/BAUD/IRQ/W1C.
- RV32 MMIO/I²C CPU firmware + sensor BFM + peripheral IRQ + ISR W1C + MRET.
- CPU-driven UART MMIO polling: TX `0xA5`, RX `0x3C`, DATA read-to-clear, RAM PASS marker, no unexpected trap.

The Icarus job in CI #728 verified the current RISC library guard: **13 required files, 54 instruction entries (40 RV32I including FENCE + 8 RV32M + 6 Zicsr), 109 validation rows**, synchronized source/library CSV copies and valid internal README links.

## RTL/source locations

- `rtl/rv32im_zicsr_singlecycle_core.sv`: 32-bit CPU core.
- `rtl/rv32m_booth_radix4.sv`: Booth radix-4 multiplier and CSA compressor.
- `rtl/i2c_master_mmio.sv`: I²C MMIO controller.
- `rtl/uart_mmio.sv`: UART MMIO peripheral.
- `rtl/rv32_mmio_i2c_demo_top.sv`: CPU + ROM/RAM + I²C/UART MMIO top.
- `rtl/rv32_fpga_demo_top.sv`: separate compact FPGA demonstrator (64-word ROM and 64-word RAM).
- `rtl/rv32_dii_endpoint_top.sv`: simulation-only DII injection endpoint, not the FPGA top.
- `tb/tb_uart_mmio.sv`, `tb/tb_fence.sv`, `tb/tb_rv32_mmio_i2c_demo_top.sv`: key added regressions.
- `firmware/i2c_mmio_demo.hex`: 66-word demonstration image, not compiled C.
- `docs/INSTRUCTION_MATRIX_54.csv`, `docs/VALIDATION_TEST_MATRIX.csv`: current verification matrices.

## Memory-wrapper distinction

Do not conflate the different memory configurations:
- Compact `rv32_fpga_demo_top` defaults to 64 × 32-bit instruction ROM and 64 × 32-bit data RAM (256 bytes each) under ADR-003.
- `rv32_mmio_i2c_demo_top` defaults to 128 instruction ROM words, of which 66 are initialized in the I²C demo image, and 64 data RAM words.
- DII and extended verification models use independent larger memory models for directed coverage.
All are separate wrappers/models. The numerical base addresses may overlap because instruction and data memories are Harvard-separated.

## I²C integration boundary

The CPU firmware uses I²C target address 0x50, register pointer 0x02, repeated START and read; sensor BFM returns 0x5A to x5. The test checks machine external interrupt cause 0x8000000B, W1C, MRET/MIE restoration and bus release. This is digital simulation, not physical sensor validation.

## UART integration boundary

UART MMIO base 0x40000100; registers DATA +0x00, STATUS +0x04, BAUD_DIV +0x08, CTRL +0x0C, IRQ_EN +0x10, IRQ_STATUS +0x14. 8N1, LSB first, min divider 8, default 50 MHz/115200 gives divider 434. Standalone unit test and CPU polling TX/RX integration pass. The polling test keeps IRQ_EN=0; UART ISR and PC host remain unverified. RX_RECOVER fixed CI #711's phantom 0xFF after a bad frame; corrected CI #712 and later CI #719 passed.

## Differential and formal boundaries

- Sail/DII runs compare bounded traces, not the entire ISA/state space.
- The formal CSA proof is only the modular sum-preservation invariant of the Booth compression tree, not a complete Booth or CPU proof.
- No RISC-V ACT certification or full-core formal equivalence.
- Yosys structural checks are generic and are not Quartus Fitter.
- Questa DO scripts received static validation; actual Questa vlog/vsim execution is not claimed.
- No Quartus Analysis & Synthesis/Fitter/TimeQuest/SOF/physical FPGA or real sensor evidence.

## Remaining tasks

1. Add UART Machine-mode ISR/W1C/MRET and simultaneous external/I²C/UART interrupt tests.
3. Agree exact meaning and protocol of PC control interface with supervisor; only then implement host protocol/client.
4. Set up RISC-V GCC (RV32IM, ABI ILP32; confirm CSR ISA option as needed), startup/linker/interrupt vector, C application, HEX build/load and simulation.
5. Build a waveform/artifact index with exact commands, parameters, files, PASS criteria and SHA.
6. Preserve optional FPGA gates separately; resolve memory latency/device constraints only if hardware path proceeds.

## Historical data policy

Earlier rows mentioning 39 RV32I/53 instructions, FENCE excluded, 10/11 library files, 85/102 validation rows or older CI numbers refer to the exact older commits cited with them. They are not the current baseline. Current ISA/status are maintained in `ISA_BASELINE.md`, `IMPLEMENTATION_STATUS.md`, and `PROJECT_HANDOFF_2026-12-08.md`.


## Exact-head update — CI #728

The current PR #17 head `15e3f5ac80d77656c32b2e558b37bb8effb00e1c` passed all seven workflow jobs. The Icarus log confirms CPU UART polling integration (TX 0xA5, RX 0x3C, DATA read-to-clear and RAM PASS marker; IRQ_EN=0), alongside FENCE, standalone UART and CPU/I²C sensor-BFM/IRQ/MRET integration. The current branch is still Draft/Open/Not merged and is based on `feature/mmio-i2c-controller`, not `main`.

## Exact-head update — CI #733

CI #733 run `48006277764` validated exact PR head `41847b77d71e0a04d6c52cd132e2f2460dd10551` and passed all seven jobs. This run did not validate later documentation commit `9b7f631eb33b0fec5a12d58411e090c6d0c35179`. Icarus confirmed the fetch-fault-over-MEI regression, FENCE, UART unit, CPU/I²C sensor-BFM/IRQ/MRET integration and CPU UART polling TX/RX. The UART polling program runs with `IRQ_EN=0`; this does not close the UART ISR requirement.

## Exact-head update — CI #735

The current PR #17 head `b885156d42ad8f397b3326707949beabf37e46b0` passed all seven workflow jobs in run [48007225836](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48007225836). Icarus confirmed the fetch-fault-over-MEI regression, FENCE, UART unit, CPU/I²C sensor-BFM/IRQ/MRET integration and CPU UART polling TX/RX. The library guard passed 13 required files, 54 instructions and 109 validation rows with synchronized CSV copies. The UART polling program runs with `IRQ_EN=0`; UART ISR remains open. PR #17 remains Draft/Open/Not merged and based on `feature/mmio-i2c-controller`.


## Exact-head refresh — 8 December 2026, CI #741

The current audit branch head `b6c854d1814ca5eb5656cff1c74ec10380f51942` passed all seven GitHub Actions jobs in [CI #741](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48009461881). The Quartus project-file correction added the UART RTL source and the I²C demonstration firmware HEX asset to the nested I²C integration project. No RTL or testbench files were changed by this correction.

Two board-neutral Quartus projects exist: the root project selects `rv32_fpga_demo_top`; the nested I²C project selects `rv32_mmio_i2c_demo_top`. Neither project has a selected FPGA device, pin map, I/O standards or SDC clock constraints. No Quartus Analysis & Synthesis/Fitter/TimeQuest/SOF or physical board test is claimed. Actual Questa execution is also not evidenced; CI checks DO-script paths statically only.
