# حالة التنفيذ الهندسية — RV32IM Graduation Project
**آخر تحديث موثق:** 9 ديسمبر 2026  
**الفرع:** `audit/engineering-audit-2026-12-08`  
**آخر تحقق CI كامل موثق:** CI #754 — 7/7 على الرأس `ca1064996d532aa6caae9af540de252c5a20d74d` (run ID `48324149562`).  
**آخر تعديل RTL وظيفي:** سياسة fetch-access-fault-over-MEI في commit `b7553ae2921cbff50ad063b47a86a230ec1375f3`؛ وتم تصحيح توقيت الاختبار في `15e3f5ac80d77656c32b2e558b37bb8effb00e1c`. تحديثات `9b7f...` و`b885...` توثيقية/تعليقات فقط ولا تغير منطق RTL التنفيذي.  
**Latest full CI:** #754 — 7/7 jobs PASS  
**Prior UART RX recovery CI:** #712 — 7/7 jobs PASS  
**PR:** #17 Draft / Open / Not merged

> هذا المستند مرجع الحالة الحالية. أي فقرة تاريخية في ملفات أقدم لا تتقدم على الحالة هنا. هذا المشروع هو RV32IM 32-bit، وليس مشروع المعالج 16-bit/14-instruction.

## 1. الخلاصة التنفيذية

يوجد أساس RTL رقمي لمعالج 32-bit single-cycle RV32IM مع Zicsr وMachine-mode traps/interrupts وذاكرة محلية وMMIO I²C وUART. مصفوفة ISA تضم 54 مدخلاً (40 RV32I و8 RV32M و6 Zicsr). CI #753 نجح 7/7 على الرأس `96c5a47e364a03bceea4112a8f63e4e4042126a8`. أعاد Icarus التحقق من mandatory machine CSRs وعمليات Zicsr الست وكتابة CSR، وmemory faults وFENCE وRV32M/ALU stress وI²C وUART polling واختبار تزامن ext/I²C/UART RX، وأضاف بناء GNU RISC-V GCC وتشغيل برنامج C bare-metal فعلي على النواة. حارس المكتبة تحقق من 13 ملفاً، و54 مدخلاً ISA، و111 صف تحقق مع تزامن نسخ CSV.

المشروع **ليس مكتمل المطابقة بعد**؛ ثبت مسار UART RX Machine-mode ISR واختبار تزامن مصادر ext/I²C/UART ذات المستوى المستمر. لم تُختبر بعد مقاطعات UART TX_DONE والأخطاء، ولا التقاط النبضات الخارجية القصيرة. كما لم يعتمد PC-host protocol/client، ولم تثبت مقاطعات UART TX_DONE والأخطاء أو التقاط النبضات الخارجية القصيرة. لا يوجد إثبات تشغيل فعلي على FPGA أو حساس مادي، وهذا المسار اختياري وفق استمارة التسجيل.

## 2. حالة وحدات النظام

| الوحدة / المتطلب | التنفيذ الحالي | الدليل | الحالة |
|---|---|---|---|
| RV32 single-cycle core | نواة 32-bit مع register file وALU وdecoder وbranch/load/store/CSR/trap | Icarus regressions وVerilator lint وYosys structural check وSail/DII subsets | منفذ؛ تحقق رقمي واسع وليس شهادة ISA رسمية |
| RV32I | 40 صفاً في ISA matrix: 40 base operations وتشمل FENCE وECALL وEBREAK | CI log: ISA matrix 54 unique instructions؛ PASS FENCE | فجوة FENCE مغلقة على الرأس الحالي؛ يلزم استمرار regression |
| RV32M | MUL/MULH/MULHSU/MULHU/DIV/DIVU/REM/REMU مع Booth radix-4 multiplier | 100,000 full-core checks (12,500 operand pairs × 8 operations) في سجل سابق موثق، واختبارات unit/differential إضافية | منفذ ومختبر ضمن حدود المتجهات المحددة |
| ISA capability discovery | `misa` returns zero by explicit implementation contract; `mconfigptr=0` and no platform configuration structure is published | `tb_mandatory_machine_csrs.sv` passes on CI #749 for zero reads and ignored MISA write; no alternate feature manifest is implemented | Open platform/software contract; define and test a machine-readable feature manifest, ROM descriptor or other agreed mechanism |
| Zicsr | CSRRW/CSRRS/CSRRC/CSRRWI/CSRRSI/CSRRCI | CSR access/permission/counter/interrupt regressions وDII/Sail | منفذ ومختبر ضمن التغطية الحالية |
| Machine traps/interrupts | CSR وmtvec/mepc/mcause/mtval/mstatus/mie/mip ومسار MRET؛ ext_irq متزامن | trap/interrupt regressions، CPU/I²C integration، واختبار تزامن ext+I²C+UART RX المعاد في CI #749 | UART RX ISR ومستويات المصادر المستمرة مثبتة؛ TX_DONE/error ISR والنبضات الخارجية القصيرة لم تثبت |
| I²C controller | MMIO controller مع START/Repeated START/STOP، ACK/NACK، clock stretching، timeout، IRQ/W1C | Standalone I²C BFM + CPU sensor integration؛ القيمة 0x5A وصلت إلى x5 | ناجح في المحاكاة الرقمية مع Sensor BFM |
| UART peripheral | 8N1 TX/RX، LSB-first، baud divider، status، error flags، IRQ/W1C، RX synchronizer/recovery | `tb/tb_uart_mmio.sv` وPASS UART في CI #712 | ناجح كاختبار وحدة |
| CPU ↔ UART MMIO | برنامج RV32I polling TX/RX واختبار UART RX ISR منفصل ضمن top الكامل | `tb_cpu_uart_mmio.sv` و`tb_irq_source_concurrency.sv`؛ CI #749 | polling TX/RX وRX ISR وتزامن مستويات المصادر مثبتة؛ TX_DONE/error ISR ما زالت مفتوحة |
| PC host interface | لم يعتمد بروتوكول/صياغة الواجهة بعد | لا يوجد PC client أو رسالة/تسلسل طلب/استجابة معتمد | غير مكتمل |
| C bare-metal/GCC | صورة freestanding C مبنية بـ `riscv64-unknown-elf-gcc`؛ startup/linker وIMEM/DMEM images منفصلة | CI #753: ELF32/RISC-V، entry `0x80000000`، MUL/DIVU/REMU، 13 UART bytes، DMEM store/load، PASS marker، no trap؛ job 148367773466 | متحقق بالمحاكاة الرقمية؛ لا يثبت FPGA مادي |
| waveforms | توجد VCDs لاختبارات مختارة؛ CI يحفظ أدلة سجلات/محاكاة | testbenches وCI؛ يجب تنظيم artifact catalog موحد | جزئي / يحتاج فهرسة تسليم نهائية |
| FPGA board | لا يوجد target part/pinout/Quartus fit/TimeQuest/SOF/board test | Yosys generic checks فقط | غير منفذ؛ وهو اختياري في الاستمارة |

## 3. البنية الحالية المهمة

- نواة المعالج: `rtl/rv32im_zicsr_singlecycle_core.sv`.
- طبقة النظام التجريبي: `rtl/rv32_mmio_i2c_demo_top.sv`.
- الطرفية UART: `rtl/uart_mmio.sv`.
- اختبار UART المستقل: `tb/tb_uart_mmio.sv`.
- اختبار تكامل CPU/I²C: `tb/tb_rv32_mmio_i2c_demo_top.sv`.
- Firmware I²C الحالي: `firmware/i2c_mmio_demo.hex`؛ طول الصورة 66 كلمة، بينما سعة ROM الافتراضية 128 كلمة (`IMEM_INIT_WORDS=66`, `IMEM_WORDS=128`).
- RAM البيانات في top demo: 64 كلمة؛ ROM وRAM منفصلتان في نموذج Harvard، وتستخدمان عناويناً متداخلة منطقياً في فضاءين منفصلين.
- I²C base: `0x40000000`; UART base: `0x40000100`; RAM base في demo: `0x80000000`.
- الافتراضات الافتراضية في top: `CLK_HZ=50 MHz`, `I2C_HZ=100 kHz`, `UART_BAUD_RATE=115200`.
- مصدر المقاطعة المركب: `core_irq = ext_irq | i2c_irq | uart_irq`. النواة ترى خط IRQ موحداً؛ يجب على ISR تحديد أسباب المقاطعة من سجلات المصادر ومسحها، كما يجب اختبار التزامن بين المصادر.

## 4. UART MMIO — الواجهة المثبتة

| العنوان | الاسم | الوظيفة |
|---|---|---|
| `0x40000100` | DATA | الكتابة تطلق TX byte؛ القراءة تعيد RX byte وتمسح RX_VALID |
| `0x40000104` | STATUS | RO: TX_BUSY/TX_READY/RX_VALID وأعلام الأخطاء والإكمال |
| `0x40000108` | BAUD_DIV | عدد دورات ساعة النظام لكل bit؛ الحد الأدنى 8 |
| `0x4000010C` | CTRL | bit0 TX enable، bit1 RX enable |
| `0x40000110` | IRQ_EN | bit0 RX، bit1 TX_DONE، bit2 errors |
| `0x40000114` | IRQ_STATUS | RX_VALID مستوى يزول بقراءة DATA؛ البتات 1..5 sticky W1C |

الإعداد الافتراضي 50 MHz/115200 baud ينتج divider مقرباً يساوي 434 دورة/bit. الصيغة 8 data bits، LSB first، no parity، one stop bit (8N1). لا توجد FIFO أو DMA أو RTS/CTS أو parity أو variable stop bits. التفاصيل الدقيقة في `docs/UART_MMIO_INTERFACE.md`.

## 5. أدلة CI #719

التشغيل: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48000108577 — 7/7 jobs PASS. اختبارات Icarus تضمنت FENCE، UART standalone، I²C CPU/sensor/IRQ، وCPU UART polling (`TX=0xA5`, `RX=0x3C`, RX read-to-clear، RAM PASS marker). Sail/DII: 45 smoke instructions و70 extended RV32I events.

## 5A. الأدلة السابقة CI #712

التشغيل: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47983125982

| الوظيفة | النتيجة |
|---|---|
| yosys-structural-check | success |
| verilator-lint | success |
| dii-tandem-reference | success |
| fpga-demo-system | success |
| iverilog-simulation | success |
| formal-csa-invariant | success |
| sail-rvfi-dii-reference | success |

رسائل Icarus الصريحة على SHA الحالي:
- `PASS FENCE: global ordering point, FENCE.TSO, reserved encodings, ignored rs1/rd, no side effects, and FENCE.I illegal without Zifencei`
- `PASS UART MMIO: 8N1 TX/RX, LSB-first, RX read-to-clear, overrun, framing error, glitch rejection, TX busy rejection, BAUD validation and IRQ/W1C`
- `PASS RV32 MMIO/I2C integration: CPU firmware, 7-bit sensor address, register pointer, repeated START, RXDATA, peripheral IRQ, ISR W1C and MRET`

سجل المحاكاة يحتوي تحذيرات Icarus المعروفة عن حساسية `@*` لمصفوفات داخلية في Booth/testbench؛ لم تكن أخطاء إيقاف، وانتهى job بنجاح. لا ينبغي إخفاؤها أو تسميتها fatal.

## 6. إصلاح UART RX — سجل عيب مهم

CI #711 على المرشح السابق فشل في minimum-divider RX لأن المستقبل بعد framing error أعاد تسليح كشف start بينما RX ما زال low، ففسر بقية الإطار المعطوب كإطار جديد وظهر byte وهمي `0xFF`. عولج هذا في commit `285795d3a08d552b491615224ece41e24faffa61` بإضافة حالة `RX_RECOVER` التي تنتظر عودة RX المتزامن إلى high قبل العودة إلى `RX_IDLE`. أضيف تحقق يمنع phantom RX_VALID بعد الإطار المعطوب. أعاد CI #712 الاختبار واجتازه، بما في ذلك divider الأدنى 8. هذا السجل يظل في التاريخ ولا يحذف.

## 7. حدود التوليف وFPGA

نجاح Yosys structural check يثبت اتساقاً بنيوياً عاماً للأهداف التي فحصها workflow، ولا يثبت fit على Intel MAX 10. توجد ملاحظة معمارية منفصلة في `docs/ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md`: الذاكرة الحالية تقرأ بشكل غير متزامن، بينما M9K على MAX 10/Cyclone IV synchronous؛ لا يمكن افتراض استنتاجها كـblock RAM مع الحفاظ على single-cycle latency دون قرار تصميم. إذا تقرر مسار FPGA الاختياري، يجب معالجة ذلك واختيار part/pins/clock constraints ثم تشغيل Quartus فعلياً.

## 8. خطة الإغلاق مرتبة

1. UART Machine-mode ISR: اختبار firmware يفعّل UART RX/TX interrupt ويخدم المقاطعة عبر trap handler، ويقرأ DATA أو يمسح السبب، ثم ينفذ MRET. اختبار CPU polling TX/RX أصبح PASS في CI #719/#728 (TX=0xA5 وRX=0x3C) لكنه لا يختبر ISR.
2. اختبار simultaneous IRQ: ext + I²C + UART في الوقت نفسه، ومنع retrap غير المرغوب بعد MRET.
3. تعريف PC host interface مع المشرف؛ بعدها بروتوكول موثق، PC client، frame parser، timeout/error handling، CRC إذا اعتمدت المواصفة ذلك، وtest vectors. لا تعتمد framing proposal غير مقبول كأنه requirement.
4. إعداد GCC: RV32IM + ABI ILP32 (وتحديد Zicsr إذا كان البرنامج يستخدم تعليمات CSR)، linker/startup/stack/data layout، بناء C، تنفيذ binary على النظام، وتوثيق الأمر وhash وwave/log.
5. توحيد artifact index: أوامر تشغيل كل testbench، اسم VCD، متغيرات الإعداد، expected result، CI run/SHA.
6. استكمال المواصفة المعمارية: memory map، reset behavior، interrupt source policy، UART/I²C register maps، PC protocol، والتعامل مع الأخطاء.
7. مراجعة PR #17 ودمجه يدوياً فقط بعد مراجعة الفريق؛ لا يُدمج تلقائياً إلى `main`.

## 9. مرجع المشروع والفصل عن المشروع الآخر

هذا status يخص مشروع التخرج RV32IM 32-bit فقط. مشروع 16-bit/14-opcode مستقل تماماً ويجب إبقاؤه خارج هذا المستودع ومصفوفاته. لا تخلط ملفات RTL أو تقارير الاختبار أو ISA بينهما.


## Documentation/library guard — CI #719

تم التحقق من integrity guard في Icarus job على PR merge-test commit: 13 required files، 54 ISA entries، ومصفوفة validation متزامنة بعد تحديث row 108. مصفوفة المصدر والنسخة العربية يجب أن تبقيا متطابقتين، ويعاد فحصهما في CI التالي.

## Documentation/library guard after the current audit edits

CI #714 on head `6d1e7918096d505891ca28a9eec6d653df31282f` verified the updated library guard: **13 required files**, **54 ISA entries**, and **108 validation rows**, with synchronized source/library CSV copies and all internal README links resolving.


## Exact-head verification checkpoint — 8 December 2026

- PR #17 head: `15e3f5ac80d77656c32b2e558b37bb8effb00e1c`; state Draft/Open/Not merged; base `feature/mmio-i2c-controller`, not `main`.
- GitHub Actions run #728: [7/7 jobs PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48003817654).
- The Icarus job passed the FENCE regression, standalone UART unit regression, CPU/I²C/sensor-BFM/IRQ/MRET integration, and CPU-driven UART polling firmware (`0xA5` TX, `0x3C` RX, DATA read-to-clear, RAM PASS marker; IRQ_EN=0).
- The library guard passed with 13 required files, 54 instruction entries (40 RV32I including FENCE + 8 RV32M + 6 Zicsr), 109 validation rows, synchronized CSV copies, and valid internal README links.
- The seven completed jobs: `iverilog-simulation`, `verilator-lint`, `yosys-structural-check`, `dii-tandem-reference`, `fpga-demo-system`, `formal-csa-invariant`, and `sail-rvfi-dii-reference`.
- This is bounded CI evidence only. It does not establish a UART ISR, PC-host protocol, RISC-V GCC C application, ACT certification, actual Questa/Quartus execution, FPGA fit/timing or physical sensor operation.

## Latest exact-head checkpoint — CI #735

- PR #17 head: `b885156d42ad8f397b3326707949beabf37e46b0`; branch remains Draft/Open/Not merged; base `feature/mmio-i2c-controller`.
- GitHub Actions run [#735 / 48007225836](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48007225836): **7/7 jobs PASS** on the exact head.
- Icarus `tb_trap_csr.sv`: PASS for synchronous traps, misalignment, CSR read-only protection, MRET, vectored interrupt and the tested fetch-fault-over-MEI project tie-break. The test checks cause 1 and `mepc=mtval=PC`; the retirement monitor recorded 264 events (239 retired, 25 traps).
- Icarus also passed FENCE, UART unit, I²C CPU/sensor-BFM/IRQ/MRET integration, and CPU-driven UART polling (`0xA5` TX, `0x3C` RX, read-to-clear, RAM PASS; `IRQ_EN=0`).
- The library guard passed 13 required files, 54 instruction entries and 109 validation rows with synchronized CSV copies.
- Open gates remain UART TX_DONE/error ISR causes, capture of short external interrupt pulses/event queuing beyond the ORed level input, approved PC-host protocol/client, and a real bare-metal C application built by RISC-V GCC.
- The FPGA-demo job is an automated simulation/structural check only; no Quartus Fitter/TimeQuest/SOF or physical board evidence is claimed.


## Exact-head refresh — 8 December 2026, CI #741

The current audit branch head `b6c854d1814ca5eb5656cff1c74ec10380f51942` passed all seven GitHub Actions jobs in [CI #741](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48009461881). The Quartus project-file correction added the UART RTL source and the I²C demonstration firmware HEX asset to the nested I²C integration project. No RTL or testbench files were changed by this correction.

Two board-neutral Quartus projects exist: the root project selects `rv32_fpga_demo_top`; the nested I²C project selects `rv32_mmio_i2c_demo_top`. Neither project has a selected FPGA device, pin map, I/O standards or SDC clock constraints. No Quartus Analysis & Synthesis/Fitter/TimeQuest/SOF or physical board test is claimed. Actual Questa execution is also not evidenced; CI checks DO-script paths statically only.


## Exact-head verification refresh — CI #747 (8 December 2026)

- Tested code head: `003f9a0551d2962744909190cbbfcd57fc9661d0`.
- [GitHub Actions CI #747](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48012221992) completed all 7/7 jobs successfully: Icarus, Verilator, Yosys, Formal CSA, DII tandem, Sail RVFI-DII and FPGA demo-system.
- Icarus compiled and ran `tb_irq_source_concurrency.sv`. Its dedicated firmware generator emitted 256 words; CI compared the generated image byte-for-byte against `firmware/irq_concurrency_demo.hex`.
- The regression held external IRQ, sticky I²C DONE and UART RX simultaneously while global MIE was disabled. One MEIP trap entered Machine mode; the ISR W1C-cleared I²C DONE, sampled UART STATUS, read DATA to clear RX_VALID, stored byte `0xC9` in RAM, executed MRET and returned without retrap.
- Exact Icarus log: `PASS: simultaneous external, I2C DONE and UART RX Machine-mode interrupt service; STATUS/DATA, W1C/read-clear, MRET, no level loss or retrap`.
- Evidence boundary: UART RX ISR only. TX_DONE/error ISR, short external pulse capture/event FIFO, PC-host protocol/client and GCC-built C bare-metal remain open. The top-level interrupt is the ORed level `ext_irq | i2c_irq | uart_irq`, not a per-source priority controller or event queue.
- The validation matrix has 110 synchronized data rows across the source CSV and Arabic library mirror. This simulation does not establish Quartus Fitter/TimeQuest/SOF, physical FPGA operation or a physical sensor test.


## Open architectural item — ISA capability discovery when `misa=0`

The current RTL deliberately returns zero from `misa` and the mandatory-machine-CSR regression checks that readback and the ignored write. This is not, by itself, an invalid `misa` behavior: the RISC-V Privileged Architecture permits zero to indicate that `misa` is unimplemented. However, the same specification requires the execution environment to provide a separate non-standard mechanism through which software can determine the supported ISA capabilities. The current repository documents `mconfigptr=0` and no published platform configuration structure; no alternative discovery register, ROM manifest or firmware ABI has yet been specified. Therefore this is an **open platform/software contract**, not a reason to replace `misa=0` with `0x40001100` without a design decision.

Acceptance options should be evaluated with the project supervisor: a fixed documented build-time ISA contract for a non-discovering bare-metal image may be adequate for a closed demo, while reusable runtime software needs an explicit machine-readable capability descriptor and a test that cross-checks it against implemented RV32I/RV32M/Zicsr behavior.


## Exact-head verification refresh — CI #749 (8 December 2026)

- Exact branch head: `db08937aac2aa71e05133dd114a162e7bba3ad66`.
- [GitHub Actions CI #749](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48014136690) completed all 7/7 jobs successfully: Icarus, Verilator, Yosys, Formal CSA, DII tandem, Sail RVFI-DII and FPGA demo-system.
- The Icarus job completed all 60 steps successfully. It reran mandatory machine CSR tests (including zero-valued MISA and read-only mconfigptr), all six Zicsr operations, CSR write-intent cases, memory access faults, FENCE, RV32M/ALU stress, I²C CPU/sensor integration, UART polling and simultaneous external/I²C/UART-RX interrupt service.
- The library guard passed 13 required files, 54 instruction entries, 110 validation rows, identical source/library CSV copies and valid internal README links.
- CI #749 is a verification rerun on a documentation-only head; commits `f5e5f39a5efe41b51da34705a8f4cdbac53243b1` and `db08937aac2aa71e05133dd114a162e7bba3ad66` changed documentation/matrix records, not RTL behavior.
- `misa=0` remains the deliberate RTL behavior. Its read/write behavior passed, but software ISA-capability discovery remains an open platform contract because no alternate machine-readable descriptor has been defined.
- PR #17 remains Draft/Open/Not merged, based on `feature/mmio-i2c-controller`, not `main`.


## G1 candidate — freestanding C application (verification pending)

A first compiler-produced C image has been added in `firmware/c_baremetal/`, including reset startup, a linker script with distinct IMEM/DMEM address windows, little-endian memory-image conversion, ELF/disassembly checks, and an Icarus integration testbench. The test exercises DMEM store/load, RV32M MUL/DIVU/REMU, the initialized C banner in `.rodata`, UART 8N1 transmission, UART completion/error status, and a RAM PASS marker.

The compiler sanity check completed locally with LLVM/Clang targeting `riscv32-unknown-elf`; this is not GNU GCC evidence. G1 remains **OPEN** until GitHub Actions installs `gcc-riscv64-unknown-elf`, builds the ELF/MAP/HEX images, executes the image in Icarus, observes the expected 13 UART bytes and data-memory markers, confirms no trap, and uploads the VCD/log artifacts. The top-level DMEM aperture is an optional parameter whose default remains the legacy `0x80000000`; only this dedicated C integration test selects `0x90000000`.


## G1 — bare-metal C بواسطة GNU RISC-V GCC (مكتمل بالمحاكاة)

- **الحالة:** PASS في CI #753 على SHA الدقيق `96c5a47e364a03bceea4112a8f63e4e4042126a8`.
- **التشغيل:** [GitHub Actions #753](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48322280842)، 7/7 وظائف PASS. وظيفة Icarus: 64/64 خطوة PASS.
- **بناء البرنامج:** `riscv64-unknown-elf-gcc -march=rv32im_zicsr -mabi=ilp32`; أنتج `rv32im_c_demo.elf` وMAP وdisassembly وELF header وصور IMEM/DMEM.
- **فحص الصورة:** ELF32 little-endian RISC-V، entry `0x80000000`، تعليمات MUL/DIVU/REMU في disassembly، IMEM 128 كلمة، DMEM 64 كلمة.
- **تنفيذ البرنامج:** Icarus طابق 13 بايت UART 8N1، تحميل/تخزين DMEM، نتائج MUL/DIVU/REMU، علامة `0xC0DEC0DE`، جاهزية TX وTX_DONE، عدم وجود أخطاء UART أو trap. رسالة النجاح: `PASS C BARE-METAL GCC: 13 UART bytes, DMEM data load/store, RV32M MUL/DIVU/REMU, PASS marker, retired=2334`.
- **الأثر:** artifact `rv32im-gcc-baremetal-evidence`، ID `16295435068`، digest SHA-256 `b611616d7903dd13dd2729fe229c895e0394e5d2414b1c633ca0e5605994e61d`؛ يحتوي ELF/MAP/disassembly/IMEM HEX/DMEM HEX/VCD/log.
- **الحدود:** هذا إثبات برنامج C مترجم ينفذ في RTL simulation. لا يثبت physical UART/PC، ولا Quartus/FPGA/لوحة أو حساس فعلي. لا يزال PC-host protocol مفتوحاً، كما لا تزال تغطية TX_DONE/error ISR مطلوبة.


## G2 — C bare-metal I2C sensor access (candidate, verification pending)

A second compiler-driven application and self-checking testbench candidate have been added. The application uses only CPU stores/loads through the existing single-cycle MMIO port to configure the I2C controller and perform START/address-W/register-pointer/repeated-START/address-R/read-final-NACK/STOP. It then enables the sticky DONE interrupt, takes one MEIP trap, W1C-clears the I2C cause in a direct-mode ISR at `0x800007C0`, executes MRET, and reports the sensor byte on UART.

- Local static cross-target sanity build with LLVM/Clang passed: ELF32/RISC-V entry `0x80000000`; 512-word IMEM and 64-word DMEM images; MUL/DIVU/REMU present; trap entry found at `0x800007C0`.
- The linker guard was corrected to compare the DMEM end symbol with the DMEM stack limit; the trap vector is in IMEM and must not influence the DMEM stack bound.
- G2 is **not yet verified**. GNU RISC-V GCC and Icarus execution on the exact candidate commit must pass before status changes to PASS. Physical sensor/FPGA operation remains a separate optional hardware milestone.
