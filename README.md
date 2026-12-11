# مشروع التخرج — RV32IM: أحدث حالة موثقة (11 ديسمبر 2026)

- الفرع: hardening/trap-illegal-mei-priority-20261211
- الرأس الذي اجتاز CI: 44e3cbd0af9bbe40a9809b1f221884fcf65e176a
- CI #878: 9/9 وظائف ناجحة: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48744339468
- حزمة Quartus/Questa المطابقة: Artifact 16500669059، SHA-256 للأرشيف الداخلي 43884a81c896da6c55e7d4f2082a1e040ab42b47b9b72d33a724d1e168489270.
- اختبارات Host/Protocol: 17/17 PASS.
- PC-control end-to-end: PC إلى CPU ثم UART وI2C Sensor BFM، مع CRC ورفض الرسائل غير الصحيحة وNACK/TIMEOUT recovery.
- حارس المكتبة: 13 ملفاً، 54 تعليمة، 123 صف تحقق، وخمس نسخ RTL/testbench متطابقة بايتاً ببايت.
- UART وI2C وGCC bare-metal C وVerilator وYosys وFormal CSA invariant وDII/Sail وFPGA demo وDE10-Lite wrapper: PASS.
- ISA ثابتة عند 54 مدخلاً: 40 RV32I بما فيها FENCE + 8 RV32M + 6 Zicsr؛ MRET خارج العد وFENCE.I خارج النطاق.
- main لم يتغير. PR #17 بقي Draft/Open/Not merged وقاعدته feature/mmio-i2c-controller.

## بوابات غير مغلقة
لم يثبت تشغيل Questa vlog/vsim أو Quartus Analysis & Synthesis/Fitter/TimeQuest. هدف DE10-Lite يستهدف MAX 10 10M50DAF484C7G مع ساعة 50 MHz و17 pin assignments، لكن توقيت FPGA وموارد الذاكرة لم تُحسم. لا توجد تجربة مادية للوحة أو الحساس أو USB-UART.

التقرير: docs/DEEP_AUDIT_2026-12-11.md
دليل الكمبيوتر: quartus_simulation/README_AR.md

---
## لقطات تاريخية
الأقسام التالية تاريخية؛ اعتمد CI #878 والتقرير أعلاه عند التعارض.

# أحدث لقطة حالة — 11 ديسمبر 2026

- **فرع العمل:** `hardening/hdl-cross-simulator-20261211`؛ رأس المصدر الذي اجتاز CI #853 وبُنيت منه الحزمة: `7096755fcf20a8c6c6ba3ae8d95d46f3d2b1c910`.
- **CI #853:** [ثماني وظائف تحقق + وظيفة إصدار الحزمة ناجحة](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749).
- **حزمة Quartus/Questa:** [ZIP وملف SHA-256 — 222 ملفاً](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749/artifacts/16490122875). SHA-256: `d7520d1863a84804b60e8dcb01cf96ed3d3b2a563f19424e93dc37d73feef3bb`.
- **التحقق:** Icarus وVerilator وYosys وFPGA demo وغلاف DE10-Lite وDII وSail وBooth CSA invariant اجتازت التشغيل. شملت Icarus اختبارات النواة وRV32I/RV32M وCSR/traps وUART/I²C وGCC C bare-metal وPC-control.
- **إصلاح RTL:** تقديم الاستثناءات المتزامنة الناتجة عن تعليمة load/store (عدم المحاذاة أو access fault) على مقاطعة MEI المعلقة. أضيفت أربع حالات اختبار تغطي causes 4–7، مع التحقق من MEPC/MTVAL ومنع الكتابة غير الصحيحة للذاكرة.
- **ISA:** 54 مدخلاً فريداً (40 RV32I بما فيها FENCE + 8 RV32M + 6 Zicsr)، وMRET مسار privileged إضافي خارج العد.
- **هدف اللوحة:** `RISCV_DE10_LITE.qpf/.qsf` يستهدف Intel MAX 10 `10M50DAF484C7G` مع 17 pin assignments وI/O standards وSDC. اجتاز الفاحص الساكن واختبار الغلاف الرقمي.
- **Questa/Quartus:** ملفات التشغيل وإعدادات المشروع خضعت لفحص ساكن فقط. لم يثبت تشغيل `vlog/vsim` أو Quartus Analysis & Synthesis/Fitter/TimeQuest، ولم تتم برمجة لوحة فعلية.
- **حالة الفروع:** لم أعدل `main` ولم أدمج PR #17؛ PR #17 يبقى Draft/Open/Not merged وعلى قاعدة `feature/mmio-i2c-controller`، وهو مستقل عن فرع العمل الحالي.
- **نسبة الإنجاز:** 92.3% تقدير هندسي موزون للتصميم الرقمي، وليست شهادة اعتماد أو قياساً آلياً للتغطية.

[تقرير التقدم وخطة الإكمال](docs/PROJECT_PROGRESS_AND_EXECUTION_PLAN_AR_2026-12-11.md) · [Quartus/Questa/DE10-Lite guide](quartus_simulation/README_AR.md) · [CI #853](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749)

> الأقسام الأقدم أدناه تاريخية؛ اعتمد هذه اللقطة والتقرير المؤرخ 11 ديسمبر 2026 عند التعارض.

---

## أحدث لقطة موثقة — CI #768 (9 ديسمبر 2026)

- الرأس المختبر: `f782fb7d3f1737bcd4a2551f41b5610437163af0`.
- [CI #768](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48357850397): 7/7 jobs PASS على الرأس نفسه.
- G1/G2/G3 GCC C bare-metal، UART Machine ISR، I2C sensor BFM، وsimultaneous IRQ regression اجتازت Icarus.
- فهرس التقرير: [REPORT_CI768_AR.md](docs/REPORT_CI768_AR.md)؛ الحزمة: [PACKAGE_DOWNLOAD_CI768.md](docs/PACKAGE_DOWNLOAD_CI768.md)؛ الموجات: [WAVEFORM_EVIDENCE_INDEX_CI768.md](docs/WAVEFORM_EVIDENCE_INDEX_CI768.md).
- PC control interface متطلب أساسي في استمارة التسجيل؛ UART وحده لا يثبت اكتماله. لا يوجد protocol/client/end-to-end بعد.
- PR #17 ما زال Draft/Open/Not merged وقاعدته `feature/mmio-i2c-controller`.
- ما يلي من أقسام هذا README يتضمن تاريخاً سابقاً؛ عند التعارض، اعتمد هذه اللقطة والوثائق المرتبطة بها.

# RISC-V RV32IM Graduation Project

**Project:** Design and Simulation of a 32-bit RISC-V RV32IM Microcontroller with Hardware Interrupts and I²C Sensor Communication.

This repository contains the 32-bit graduation-project RTL, verification environment, I²C sensor-model integration, UART MMIO peripheral and engineering audit documentation. It is independent of the separate 16-bit CPU project with 14 instructions.

## Current verified snapshot — 9 December 2026

- Audit branch: `audit/engineering-audit-2026-12-08`
- Latest completed exact-head verification: [CI #760 — 7/7 jobs PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48340964873) on `1cd884c50cadc5cd65300092da6a8c3e23f579da`.
- The tested commit adds the GNU RISC-V GCC bare-metal C build and an Icarus execution test; legacy firmware defaults remain unchanged.
- PR #17 remains [Draft / Open / Not merged](https://github.com/alguniedabdalluh-debug/-RISCV/pull/17); its base is `feature/mmio-i2c-controller`, not `main`.
- CI #760 verified 13 required library files, 54 instruction entries and 113 validation rows, synchronized source/Arabic CSV mirrors and valid internal README links.
- Icarus revalidated mandatory machine CSR reads and write-intent rules, FENCE, memory access faults, RV32M/ALU stress, I²C CPU/sensor-BFM/IRQ/MRET integration, CPU UART polling TX/RX, simultaneous external/I²C/UART-RX interrupt service, and three GNU GCC bare-metal C programs (baseline, I²C ISR, UART ISR).
- UART RX/TX_DONE/error Machine-mode ISR cases and simultaneous persistent external/I²C/UART interrupt levels passed in CI #760. The UART C ISR regression records seven Machine ISR services and checks RX read-clear, sticky W1C, MRET, and decoded TX output.
- All seven CI #755 jobs passed: Icarus simulation, Verilator lint, Yosys structural check, DII tandem reference, FPGA demo system, formal CSA invariant and Sail RVFI-DII reference.

## Current status at a glance

Implemented and digitally verified within bounded regressions: RV32IM core RTL, 54-entry selected ISA matrix, Machine CSR/trap paths, RV32M arithmetic, I²C controller and CPU sensor-BFM flow, standalone UART MMIO, CPU-driven UART polling TX/RX, UART RX/TX_DONE/error Machine-mode ISR coverage, three GCC C bare-metal workloads, and simultaneous external/I²C/UART RX level service through the existing combined MEIP input.

Still open: ISA-capability discovery for the deliberate `misa=0` implementation; capture/queuing of short external interrupt pulses; PC-host interface definition and client/protocol; final waveform/evidence catalog and formal closure of peripheral corner cases. The GNU RISC-V GCC C application is now built and executed in RTL simulation. FPGA board and physical sensor are optional in the registration form.

## Engineering navigation

- [Approved-form requirements and acceptance status](docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md)
- [Implementation status](docs/IMPLEMENTATION_STATUS.md)
- [G1 bare-metal C/GCC bring-up status](docs/C_BAREMETAL_GCC_STATUS.md)
- [G2 C-driven I2C sensor access status](docs/C_BAREMETAL_I2C_STATUS.md)
- [Full engineering handoff](docs/PROJECT_HANDOFF_2026-12-08.md)
- [Architecture and interface](docs/ARCHITECTURE_AND_INTERFACE.md)
- [ISA baseline and FENCE decision](docs/ISA_BASELINE.md)
- [UART MMIO interface and verification](docs/UART_MMIO_INTERFACE.md)
- [CPU-to-UART and interrupt integration](docs/CPU_UART_INTEGRATION.md)
- [ISA matrix](docs/INSTRUCTION_MATRIX_54.csv)
- [Validation matrix](docs/VALIDATION_TEST_MATRIX.csv)
- [RISC project documentation library](مشروع%20RISC/README.md)

## Important evidence boundaries

CI #760 validated exact audit-branch head `1cd884c50cadc5cd65300092da6a8c3e23f579da`. The audit branch remains a draft PR branch, not `main`. They are not a RISC-V ACT certification, complete formal proof of the core, physical sensor test, Intel Quartus Fitter/TimeQuest result, or FPGA bitstream/board operation. The FPGA-demo job is a digital simulation/structural target. Actual Questa `vlog/vsim` execution has not been established. The combined interrupt is a level OR, not a per-source priority controller or event FIFO. Do not report the audit branch as merged into `main`.

The RTL deliberately returns zero from `misa`. Its CSR access behavior is tested, but the separate non-standard platform mechanism required for software capability discovery has not yet been specified. Do not replace `misa=0` with a nonzero value without an explicit architectural decision.


## G1 — bare-metal C bring-up (verified in CI #753)

A freestanding C image, RV32 startup, linker script, separate IMEM/DMEM image generation and a CPU+UART integration test have been added under `firmware/c_baremetal/`. CI #753 built the ELF32/RISC-V executable using `riscv64-unknown-elf-gcc`, audited its entry point and RV32M disassembly, generated 128-word IMEM and 64-word DMEM images, then executed the compiled program on the production single-cycle core in Icarus. The testbench verified 13 UART bytes, DMEM store/load, MUL/DIVU/REMU, the RAM PASS marker, UART completion/error status and no trap. Exact log: `PASS C BARE-METAL GCC: 13 UART bytes, DMEM data load/store, RV32M MUL/DIVU/REMU, PASS marker, retired=2334`. See [run #753](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48322280842) and artifact `rv32im-gcc-baremetal-evidence` (ID 16295435068). This is digital simulation evidence, not physical UART/PC or FPGA operation.


## G2 — C-driven I2C sensor transaction (verified in CI #755)

A second freestanding C application has been added alongside the G1 baseline. It drives START, address-W, register pointer write, repeated START, address-R, final-byte NACK and STOP through CPU MMIO accesses; then enables the I2C DONE interrupt, clears it in a direct-mode Machine ISR through W1C, returns with MRET, and reports the sensor value through UART. The testbench reuses the stateful sensor-register BFM and checks the bus sequence, byte 0x5A, exactly one MEIP trap, interrupt deassertion, the arithmetic/RAM markers and the UART banner. CI #755 passed on exact head `dd09591483ae17dac3543e1e73907ccf75d6f7dc`. GNU `riscv64-unknown-elf-gcc` built the ELF32/RISC-V image, and Icarus printed `PASS C BARE-METAL I2C GCC: sensor=0x5A, START/WRITE/RESTART/READ/NACK/STOP, DONE IRQ/W1C/MRET, 15 UART bytes, no trap loss; retired=24412`. The ELF, MAP, disassembly, IMEM/DMEM images, VCD and log are in artifact `rv32im-gcc-baremetal-i2c-evidence` (ID 16297966226, SHA-256 `75f73103e151cefcbba8aaba7d6eedd51faf77986206504f13f8ff76503ca429`). This is digital simulation with a behavioral sensor BFM, not a physical sensor/FPGA result.


## G3 — GNU GCC UART Machine-mode ISR regression (PASS in CI #760)

A freestanding C image and Icarus integration test are being added to cover CPU-level RX_VALID/DATA read-to-clear, TX_DONE, FRAME_ERROR, RX_OVERRUN, CONFIG_ERROR, TX_OVERRUN and pending TX_DONE unmasking. The candidate expects seven Machine-mode ISR services with W1C and MRET. G3 passed in CI #760 on exact head `1cd884c50cadc5cd65300092da6a8c3e23f579da`: GCC built the ELF32/RISC-V image, Icarus printed `PASS C BARE-METAL UART ISR GCC: RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN Machine ISR, RX read-clear, W1C, 7 traps, 17 UART TX bytes; retired=4340`, and the ELF/MAP/disassembly/IMEM/DMEM/VCD/log evidence was uploaded as artifact `rv32im-gcc-baremetal-uart-isr-evidence` (ID `16301534746`). This is RTL simulation, not physical UART or PC-host validation. See [UART Machine ISR verification status](docs/UART_MACHINE_ISR_STATUS.md).


## Latest exact-head regression — CI #760

All seven workflow jobs passed on `1cd884c50cadc5cd65300092da6a8c3e23f579da`. Icarus also verified fetch-fault-over-interrupt priority, the three-source external/I²C/UART concurrency test, G1/G2/G3 GNU GCC C workloads, and the 113-row library integrity guard. Artifacts include `project-risc-library-snapshot` (ID `16303817324`), `iverilog-simulation-log` (ID `16303887206`), G1/G2/G3 ELF and waveform evidence, Yosys reports, and DII/Sail reference logs. See [CI #760](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48340964873).


## PC control interface — implementation baseline

The PC-control requirement is being implemented as a framed UART/USB-serial command interface. The PC is a request initiator; RV32 firmware validates requests and performs bounded I2C register operations through the existing MMIO master. The CPU remains the sole I2C controller. Protocol v1, host CLI and verification plan: [PC_CONTROL_PROTOCOL_V1.md](docs/PC_CONTROL_PROTOCOL_V1.md). This is an in-progress implementation gate until the exact-head GCC build and end-to-end Icarus test pass; do not report PC-host acceptance before CI evidence.


## DE10-Lite board target — exact device wrapper added

The board-specific project is RISCV_DE10_LITE.qpf / RISCV_DE10_LITE.qsf, targeting Intel MAX 10 10M50DAF484C7G. The wrapper maps 50 MHz clock, active-low KEY0 reset, SW0 external IRQ, ten LEDs, Arduino UART D0/D1, and open-drain I2C SDA/SCL. A dedicated Icarus/Verilator regression exercises the board wrapper with the CPU sensor-read/interrupt/MRET scenario. Pin-level simulation is not a substitute for Quartus synthesis/Fitter/TimeQuest or physical board validation. See quartus_simulation/DE10_LITE_BOARD_TARGET_AR.md.


## تحديث هندسي — 11 ديسمبر 2026 (DE10-Lite + I2C filtering)

تم إعداد هدف DE10-Lite الفعلي على فرع hardening/hdl-cross-simulator-20261211، مع QPF/QSF مخصصين لجهاز 10M50DAF484C7G، وغلاف pin-level، وSDC بساعة 50MHz، واختبار HDL للوحة الافتراضية. أضيف مرشح SDA/SCL يرفض النبضات القصيرة، مع اختبار مستقل يعمل في Icarus وVerilator، وأضيف اختبار Questa مستقل إلى run_all.do.

CI #842 اكتمل بنجاح على الرأس ec3548439ac11a9ecd813671c58856b4c460ea97: Icarus 80/80، Verilator 24/24، DE10-Lite wrapper 9/9، FPGA demo 10/10، Yosys 7/7، formal CSA invariant 6/6، DII 9/9، Sail RVFI-DII 8/8. Package-release كان skipped لأن الحدث push وليس PR.

هذا لا يعني تشغيل Questa أو Quartus. يجب على المستخدم تشغيل Questa run_all.do، وفتح RISCV_DE10_LITE.qpf وتشغيل Analysis & Synthesis وFitter وTimeQuest ومراجعة المسارات غير المقيدة. لا توجد برمجة لوحة حقيقية أو قياسات فيزيائية مؤكدة.
