# أحدث لقطة حالة — 11 ديسمبر 2026

- فرع التدقيق الحالي: \`audit/engineering-audit-2026-12-08\` — رأس التحديث الوثائقي والحزمي الحالي \`8e6fcd3bd3554d90bc561a0aaa37aa80a1fedc75\`.
- مرجع أدلة RTL/المحاكاة الرقمية: \`f8c6b1117a7f2226f78e0a3d5af4131f2695ad71\`، CI #807: سبع وظائف ناجحة من سبع، بما فيها Icarus وVerilator وYosys وCSA invariant وDII/Sail وFPGA demo.
- مصفوفة ISA: 54 مدخلاً (40 RV32I بما فيها FENCE + 8 RV32M + 6 Zicsr). مكتبة المشروع: 13 ملفاً مطلوباً و117 صف تحقق.
- أضيف فاحص ساكن لمشروعي Quartus، ومسار top-level \`IMEM_INIT_FILE\` لصورة ROM في المشروع المتداخل، وأدوات أرشفة ZIP تحتفظ بأسماء UTF-8 وتختبر ثبات البناء.
- أضيف workflow لبناء حزمة إصدار من نفس تشغيل CI بعد نجاح كل وظائف التحقق، مع سجلات Icarus وموجاته وmanifest وSHA-256.
- تقدير إكمال التصميم الرقمي الموزون: **92.3%**؛ المنهجية التفصيلية في \`docs/PROJECT_PROGRESS_AND_EXECUTION_PLAN_AR_2026-12-11.md\`.
- **لم يثبت تشغيل Questa الفعلي أو Quartus Analysis & Synthesis/Fitter/TimeQuest** في هذه اللقطة. نتائج Icarus/VCD/FST ليست Questa/WLF.
- \`main\` لم يُستهدف بأي commit في هذه المهمة؛ وPR #17 بقي Draft/Open/Not merged وقاعدته ليست \`main\`.

[تقرير التقدم والخطة التفصيلية](docs/PROJECT_PROGRESS_AND_EXECUTION_PLAN_AR_2026-12-11.md) · [CI #807](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48445295494)

> الأقسام الأقدم أدناه تاريخية؛ اعتمد هذه اللقطة والتقرير المؤرخ 11 ديسمبر 2026 عند التعارض.

---

> **الحالة الحاكمة — 9 ديسمبر 2026 / CI #800:** `98a3fa941a988ce31aee968a8a981aa656556552` اجتاز 7/7 وظائف؛ Icarus 77/77؛ 54 تعليمة؛ 117 صف تحقق. تم اعتماد PC-control وGCC C bare-metal وUART RX/TX_DONE/error Machine ISR واختبار IRQ_EN المحجوز وI²C held-SDA regression في المحاكاة الرقمية. التفاصيل والسجلات في [CI #800](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48382234441).
>
> لا تعني هذه النتيجة تشغيل عتاد فعلي أو Quartus fit/TimeQuest أو اتصال PC مادي. PR #17 ما زال Draft/Open/Not merged وعلى base `feature/mmio-i2c-controller`.

---



---

> **تحديث الحالة — 9 ديسمبر 2026، CI #768:** الرأس `f782fb7d3f1737bcd4a2551f41b5610437163af0` اجتاز CI #768 بنتيجة 7/7 (run ID `48357850397`). تمت إعادة اختبارات Icarus/Verilator/Yosys/Formal CSA/DII/Sail/FPGA-demo على هذا الرأس. سجل Icarus يؤكد Trap/CSR/FENCE، UART/I2C، تزامن IRQ، وبناء وتشغيل GCC G1/G2/G3. الملفات المرجعية الجديدة: `docs/REPORT_CI768_AR.md` و`docs/PACKAGE_DOWNLOAD_CI768.md` و`docs/WAVEFORM_EVIDENCE_INDEX_CI768.md`.  
> **تصحيح متطلب:** واجهة تحكم PC للتواصل مع المستشعرات متطلب أساسي صريح في استمارة التسجيل؛ لا يغلقه وجود UART. يلزم protocol/client/end-to-end.  
> **حدود:** لا ادعاء بالتقاط external IRQ pulses قصيرة، ولا Quartus/board/sensor physical pass، ولا ACT/full-core formal proof. PR #17 يبقى Draft/Open/Not merged وعلى base `feature/mmio-i2c-controller`.  
> هذا التحديث أحدث من أي رأس أو CI تاريخي موصوف في متن المستند أدناه؛ احتفظ بالتاريخ دون اعتباره الحالة الحية.

# حالة التنفيذ الهندسية — RV32IM Graduation Project
**آخر تحديث موثق:** 9 ديسمبر 2026 — CI #766  
**الفرع:** `audit/engineering-audit-2026-12-08`  
**آخر تحقق CI كامل موثق:** CI #766 — 7/7 على الرأس `b246b493adbd95423d1c56f6987c233c6cf7c70e` (run ID `48354218855`).  
**آخر تعديل RTL وظيفي:** سياسة fetch-access-fault-over-MEI في commit `b7553ae2921cbff50ad063b47a86a230ec1375f3`؛ وتم تصحيح توقيت الاختبار في `15e3f5ac80d77656c32b2e558b37bb8effb00e1c`. تحديثات `9b7f...` و`b885...` توثيقية/تعليقات فقط ولا تغير منطق RTL التنفيذي.  
**Latest full CI:** #766 — 7/7 jobs PASS  
**Prior UART RX recovery CI:** #712 — 7/7 jobs PASS  
**PR:** #17 Draft / Open / Not merged

> هذا المستند مرجع الحالة الحالية. أي فقرة تاريخية في ملفات أقدم لا تتقدم على الحالة هنا. هذا المشروع هو RV32IM 32-bit، وليس مشروع المعالج 16-bit/14-instruction.

## 1. الخلاصة التنفيذية

المشروع يضم نواة 32-bit single-cycle RV32IM + Zicsr، وMachine-mode traps/interrupts، وذاكرة محلية وMMIO لـI²C وUART. مصفوفة ISA المعتمدة ثابتة عند 54 مدخلاً (40 RV32I + 8 RV32M + 6 Zicsr؛ MRET خارج العدد وFENCE.I غير مدعومة). اجتاز الرأس الحالي `b246b493adbd95423d1c56f6987c233c6cf7c70e` تشغيل CI #766 بنتيجة 7/7. سجل Icarus في التشغيل نفسه يثبت اجتياز اختبارات ISA/retirement، و100,000 تحقق RV32M على مستوى النواة، و190,000 تحقق RV32I ALU، و401,024 مقارنة Booth، وtrap/CSR/FENCE/access-fault/X-safety، وUART/I²C، وتزامن IRQ، وبرامج GCC C bare-metal الثلاثة G1/G2/G3. حارس المكتبة تحقق من 13 ملفاً مطلوباً، و54 تعليمة، و113 صف تحقق، وتطابق نسختي CSV وروابط README.

المخرجات الرقمية المثبتة تشمل: G1 (2,334 retired؛ 13 UART bytes)، G2 (sensor BFM=0x5A؛ DONE IRQ/W1C/MRET؛ 15 UART bytes؛ 24,412 retired)، وG3 (RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN؛ 7 Machine traps؛ 17 UART TX bytes؛ 4,340 retired). هذه أدلة GNU RISC-V GCC build وتشغيل على RTL simulation، وليست إثبات تشغيل فعلي على لوحة أو حساس مادي.

**المتبقي الأساسي حسب الاستمارة:** واجهة تحكم PC للتواصل مع المستشعرات ما زالت غير مكتملة؛ UART MMIO موجود ومختبر، لكن لا يوجد حتى الآن بروتوكول PC-host موثق وعميل PC واختبار end-to-end يثبت مسار الطلب/الاستجابة. آلية اكتشاف قدرات المنصة برمجياً ما زالت غير محددة بسبب `misa=0`. كما يحتاج فهرس الموجات والأدلة إلى استكمال. عقد external IRQ الحالي موثق Level-sensitive مع مزامن ثنائي المراحل؛ الاختبارات تثبت مستويات مستمرة/معلقة ولا تدعي التقاط نبضات قصيرة، لكن التقاط النبضات القصيرة ليس متطلباً ضمن العقد الحالي. لا يوجد إثبات Quartus Fitter/TimeQuest أو FPGA board أو حساس مادي، وهذه إضافات اختيارية مشروطة بتوفر العتاد.

## 2. حالة وحدات النظام

| الوحدة / المتطلب | التنفيذ الحالي | الدليل | الحالة |
|---|---|---|---|
| RV32 single-cycle core | نواة 32-bit مع register file وALU وdecoder وbranch/load/store/CSR/trap | Icarus regressions وVerilator lint وYosys structural check وSail/DII subsets | منفذ؛ تحقق رقمي واسع وليس شهادة ISA رسمية |
| RV32I | 40 صفاً في ISA matrix: 40 base operations وتشمل FENCE وECALL وEBREAK | CI log: ISA matrix 54 unique instructions؛ PASS FENCE | فجوة FENCE مغلقة على الرأس الحالي؛ يلزم استمرار regression |
| RV32M | MUL/MULH/MULHSU/MULHU/DIV/DIVU/REM/REMU مع Booth radix-4 multiplier | 100,000 full-core checks (12,500 operand pairs × 8 operations) في سجل سابق موثق، واختبارات unit/differential إضافية | منفذ ومختبر ضمن حدود المتجهات المحددة |
| ISA capability discovery | `misa` returns zero by explicit implementation contract; `mconfigptr=0` and no platform configuration structure is published | `tb_mandatory_machine_csrs.sv` passes on CI #749 for zero reads and ignored MISA write; no alternate feature manifest is implemented | Open platform/software contract; define and test a machine-readable feature manifest, ROM descriptor or other agreed mechanism |
| Zicsr | CSRRW/CSRRS/CSRRC/CSRRWI/CSRRSI/CSRRCI | CSR access/permission/counter/interrupt regressions وDII/Sail | منفذ ومختبر ضمن التغطية الحالية |
| Machine traps/interrupts | CSR وmtvec/mepc/mcause/mtval/mstatus/mie/mip ومسار MRET؛ ext_irq متزامن | trap/interrupt regressions، CPU/I²C integration، واختبار تزامن ext+I²C+UART RX المعاد في CI #749 | UART RX/TX_DONE/error ISR ومستويات المصادر المستمرة مثبتة؛ النبضات الخارجية القصيرة لم تثبت |
| I²C controller | MMIO controller مع START/Repeated START/STOP، ACK/NACK، clock stretching، timeout، IRQ/W1C | Standalone I²C BFM + CPU sensor integration؛ القيمة 0x5A وصلت إلى x5 | ناجح في المحاكاة الرقمية مع Sensor BFM |
| UART peripheral | 8N1 TX/RX، LSB-first، baud divider، status، error flags، IRQ/W1C، RX synchronizer/recovery | `tb/tb_uart_mmio.sv` وPASS UART في CI #712 | ناجح كاختبار وحدة |
| CPU ↔ UART MMIO | برنامج RV32I polling TX/RX واختبار UART RX ISR منفصل ضمن top الكامل | `tb_cpu_uart_mmio.sv` و`tb_irq_source_concurrency.sv`؛ CI #749 | polling TX/RX وRX/TX_DONE/error ISR وتزامن مستويات المصادر مثبتة؛ النبضات الخارجية القصيرة ما زالت مفتوحة |
| PC host control interface | واجهة تحكم PC مذكورة صراحة في استمارة التسجيل للتواصل مع المستشعرات؛ UART موجود كطبقة نقل محتملة | لا يوجد protocol/frame/command specification معتمد، ولا PC client أو end-to-end request/response regression | متطلب أساسي غير مكتمل؛ يلزم تثبيت العقد ثم التنفيذ والاختبار |
| C bare-metal/GCC | صورتا C freestanding مبنيتان بـ `riscv64-unknown-elf-gcc`؛ startup/linker وIMEM/DMEM images منفصلة | CI #760: G1 PASS؛ G2 قراءة الحساس النموذجي `0x5A` مع DONE ISR/W1C/MRET؛ G3 UART RX/TX_DONE/error ISR، سبع مرات Trap و17 بايت TX | متحقق بالمحاكاة الرقمية مع sensor BFM؛ لا يثبت FPGA مادي |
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

The historical audit branch head `b6c854d1814ca5eb5656cff1c74ec10380f51942` passed all seven GitHub Actions jobs in [CI #741](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48009461881). The Quartus project-file correction added the UART RTL source and the I²C demonstration firmware HEX asset to the nested I²C integration project. No RTL or testbench files were changed by this correction.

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


## G1 — bare-metal C بواسطة GNU RISC-V GCC (مكتمل بالمحاكاة)

- **الحالة:** PASS في CI #753 على SHA الدقيق `96c5a47e364a03bceea4112a8f63e4e4042126a8`.
- **التشغيل:** [GitHub Actions #753](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48322280842)، 7/7 وظائف PASS. وظيفة Icarus: 64/64 خطوة PASS.
- **بناء البرنامج:** `riscv64-unknown-elf-gcc -march=rv32im_zicsr -mabi=ilp32`; أنتج `rv32im_c_demo.elf` وMAP وdisassembly وELF header وصور IMEM/DMEM.
- **فحص الصورة:** ELF32 little-endian RISC-V، entry `0x80000000`، تعليمات MUL/DIVU/REMU في disassembly، IMEM 128 كلمة، DMEM 64 كلمة.
- **تنفيذ البرنامج:** Icarus طابق 13 بايت UART 8N1، تحميل/تخزين DMEM، نتائج MUL/DIVU/REMU، علامة `0xC0DEC0DE`، جاهزية TX وTX_DONE، عدم وجود أخطاء UART أو trap. رسالة النجاح: `PASS C BARE-METAL GCC: 13 UART bytes, DMEM data load/store, RV32M MUL/DIVU/REMU, PASS marker, retired=2334`.
- **الأثر:** artifact `rv32im-gcc-baremetal-evidence`، ID `16295435068`، digest SHA-256 `b611616d7903dd13dd2729fe229c895e0394e5d2414b1c633ca0e5605994e61d`؛ يحتوي ELF/MAP/disassembly/IMEM HEX/DMEM HEX/VCD/log.
- **الحدود:** هذا إثبات برنامج C مترجم ينفذ في RTL simulation. لا يثبت physical UART/PC، ولا Quartus/FPGA/لوحة أو حساس فعلي. لا يزال PC-host protocol مفتوحاً، كما لا تزال تغطية TX_DONE/error ISR مطلوبة.


## G2 — C bare-metal I2C sensor access (متحقق في CI #755)

- **الحالة:** PASS بالمحاكاة الرقمية على commit `dd09591483ae17dac3543e1e73907ccf75d6f7dc`، تشغيل [CI #755](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48327766772)، 7/7 وظائف PASS، ووظيفة Icarus 68/68 خطوة PASS.
- GNU `riscv64-unknown-elf-gcc` أنتج `rv32im_c_i2c_demo.elf` وMAP وdisassembly، وصور IMEM 512 كلمة وDMEM 64 كلمة.
- فحص ELF: ELF32 little-endian RISC-V، entry `0x80000000`، `.trap` عند `0x800007C0`، وتعليمات MUL/DIVU/REMU/MRET في disassembly.
- نموذج الحساس راقب المعاملة على SCL/SDA: START، العنوان `0xA0`، مؤشر السجل `0x02`، repeated START، العنوان `0xA1`، القراءة، NACK النهائي وSTOP؛ قيمة RXDATA = `0x5A`.
- خدمة المقاطعة: MEIP `mcause=0x8000000B`، مصدر DONE واحد، W1C لمسح IRQ_STATUS، deassertion، وMRET لاستعادة MIE؛ الاختبار أكد عدم فقد أو إعادة تفعيل المقاطعة.
- خرج UART: 15 بايت `RV32 I2C PASS\\r\\n`، جميعها طابقت، ولم تُرصد أخطاء UART أو trap غير متوقع.
- سجل النجاح: `PASS C BARE-METAL I2C GCC: sensor=0x5A, START/WRITE/RESTART/READ/NACK/STOP, DONE IRQ/W1C/MRET, 15 UART bytes, no trap loss; retired=24412`.
- artifact `rv32im-gcc-baremetal-i2c-evidence`، ID `16297966226`، SHA-256 `75f73103e151cefcbba8aaba7d6eedd51faf77986206504f13f8ff76503ca429`، ويتضمن ELF/MAP/disassembly/ELF header/IMEM HEX/DMEM HEX/VCD/log.
- **حدود الدليل:** محاكاة RTL مع BFM لحساس سلوكي؛ لا تثبت حساساً مادياً أو Quartus أو FPGA أو واجهة PC، ونتائج I²C الرقمية لا تقيس خصائص كهربائية على اللوحة.


## G3 — UART Machine-mode TX_DONE and error-source ISR (candidate, verification pending)

A third freestanding GCC workload and Icarus integration test have been added. It deliberately exercises seven CPU-level Machine-mode services: RX_VALID/DATA read-clear, TX_DONE, FRAME_ERROR, combined RX_VALID+RX_OVERRUN while MIE is masked, CONFIG_ERROR, TX_OVERRUN while TX is busy, and a pending TX_DONE unmasked after the overrun ISR. The direct vector is `0x80000800`; test memory is 1024-word IMEM and 64-word DMEM. A local LLVM/Clang build passed ELF32/RISC-V, RV32M instructions and the trap-vector image guard. This is static preflight only; G3 remains OPEN until exact-head GNU RISC-V GCC and Icarus execution passes all frame, counter, W1C, MRET and RAM-marker assertions.


## 12. آخر تحقق شامل — CI #760 (9 ديسمبر 2026)

- الرأس المختبر: `1cd884c50cadc5cd65300092da6a8c3e23f579da` على الفرع `audit/engineering-audit-2026-12-08`؛ جميع الوظائف السبع نجحت: Icarus، Verilator، Yosys، formal CSA invariant، FPGA demo simulation، DII tandem، وSail RVFI-DII.
- Icarus: أولوية fetch access fault على external IRQ؛ trap/CSR وMRET؛ FENCE؛ external IRQ masking؛ Zicsr/counters/MIP/write-intent؛ memory access faults؛ UART/I²C unit regressions؛ CPU polling UART؛ تزامن external+I²C DONE+UART RX؛ G1/G2/G3 GCC firmware.
- G1: 13 UART bytes، DMEM load/store، MUL/DIVU/REMU، PASS marker، 2334 retired.
- G2: sensor BFM value `0x5A`، START/WRITE/RESTART/READ/NACK/STOP، DONE IRQ/W1C/MRET، 15 UART bytes، 24412 retired.
- G3: UART RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN ISR، RX read-clear، W1C، 7 Machine traps، 17 UART TX bytes، 4340 retired. Artifact ID `16301534746`.
- Integrity guard: 13 library files، 54 ISA instructions، 113 validation rows، source/Arabic CSV synchronized، internal README links resolve.
- Evidence artifacts: G1/G2/G3 ELF and simulation bundles، VCD waveforms، Icarus full log، project library snapshot، Yosys reports، DII/Sail logs. CI run: `48340964873`.

حدود الاستنتاج: هذه نتائج محاكاة RTL وفحوص lint/structural/reference المحددة. لا تثبت physical UART أو PC client، ولا FPGA fit/TimeQuest/SOF/board operation، ولا sensor مادي. كما أن إثبات التزامن يخص مصادر level المستمرة على خط MEIP المجمّع، ولا يثبت التقاط نبضات خارجية قصيرة أو event FIFO.


---

## الحالة المرجعية المحدثة — CI #765 (9 ديسمبر 2026)

هذه الفقرة هي ملخص الحالة الأحدث لهذا المستند. الأقسام السابقة أدناه/أعلاه تحفظ سجلاً تاريخياً ولا تمثل آخر نقطة تحقق إذا ذكرت CI أقدم.

- **Exact tested commit:** `2dc31d04d16394dd350f657a1956e92c41efcc78`.
- **Workflow:** [CI #765](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48347209799), completed/success, **7/7 jobs PASS**.
- **PR #17:** Draft/Open/Not merged؛ base `feature/mmio-i2c-controller`. لم يحدث merge أو تغيير base.
- **ISA matrix:** 54 entries (40 RV32I + 8 RV32M + 6 Zicsr). MRET يبقى دعم trap-return منفصلاً ولا يضاف إلى العدد.
- **Validation/library guard:** 113 validation rows، 13 required library files، نسختا CSV متزامنتان وروابط README الداخلية سليمة بحسب CI #765. لا يعني عدد الصفوف عدد ميزات مستقلة مكتملة.
- **GCC C bare-metal:** G1 PASS (2,334 retired؛ 13 UART bytes)، G2 PASS (sensor BFM=0x5A؛ DONE IRQ/W1C/MRET؛ 15 UART bytes؛ 24,412 retired)، G3 PASS (RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN؛ 7 Machine traps؛ 17 UART TX bytes؛ 4,340 retired). كلها بناء GNU RISC-V GCC وتنفيذ على RTL simulation.
- **UART ISR:** RX وTX_DONE وأسباب الأخطاء المذكورة مثبتة ببرنامج C GCC وMachine ISR؛ لا تصفها بعد الآن بأنها غير مثبتة.
- **Simultaneous IRQ:** external + I2C DONE + UART RX نجحت في السيناريو المختبر. الدليل يخص مستويات/مصادر pending مستمرة كما نفذها الاختبار، ولا يثبت التقاط نبضات external القصيرة.
- **FENCE:** اختبار FENCE محافظ global ordering point ناجح؛ FENCE.I غير مدعومة خارج Zifencei وتبقى illegal.
- **PC-host:** واجهة تحكم PC للتواصل مع المستشعرات مذكورة صراحة ضمن المخرجات المطلوبة. وجود UART لا يثبت اكتمال واجهة التحكم؛ يلزم بروتوكول موثق وعميل PC واختبار end-to-end.
- **Capability discovery:** `misa=0` مقصود وفق contract الحالي، لكن آلية platform feature discovery البديلة ما زالت تحتاج اتفاقاً وتوثيقاً واختبار C قبل اعتمادها.
- **FPGA/physical sensor:** نموذج FPGA على DE10-Lite والحساس المادي اختياريان ومشروطان بتوفر العتاد. CI FPGA demo هو RTL simulation وليس Quartus Fitter/TimeQuest أو تشغيل لوحة فعلية.
- **Evidence boundary:** Verilator/Yosys/Sail/DII وformal CSA checks أدلة ضمن حدود وظائفها؛ ليست ACT certification ولا formal proof شاملاً للمعالج.

### Artifacts — CI #765

| Evidence | Artifact ID | SHA-256 / ملاحظة |
|---|---:|---|
| Project library snapshot | 16307655786 | `03463a0cc1f6bb539042a8daa875e2a7f526336d0d8e92eb15782908979f5560` |
| Icarus simulation log | 16307835542 | `2f2bfbc2f08b100aff6655083d8157503dc7dbfe846b3e9932151840a8844334` |
| GCC G1 bare-metal | 16307870002 | `67223de933867829a1a8b14bb822e68a807f1084b61e37f2851fc9246dd270c7` |
| GCC G2 I2C | 16305254686 | `5e6ea187a94bd891f41447f4d59591cd64325f0a6fc522f21085fa799a86cafc` |
| GCC G3 UART ISR | 16307905025 | `81d96198c16ba2225bad75bbaf018f9f0a90781571b2d8afff40c788e1294869` |
| Yosys synthesis reports | 16306621351 | Structural checks only |
| FPGA demo system | 16306591383 | RTL simulation only |
| Sail RVFI-DII reference | 16306327404 | Reference scope only |
| Direct DII tandem logs | 16305788947 | Reference scope only |

Artifacts expiration recorded: 2027-03-09. Preserve copies before expiry.

### Work remaining — ranked by requirement risk

1. Implement and verify the required PC-control interface: define an approved host protocol, frame/command/response/error semantics, implement a PC client or formal host BFM, and add end-to-end tests through CPU MMIO to the sensor/peripherals. UART presence alone does not close this requirement.
2. Agree a non-standard platform capability descriptor/ROM manifest because `misa=0`; then add RTL/software tests. Do not add CSR or change misa without a reviewed contract.
3. Build a unified waveform/evidence catalog with exact VCD names, commands, parameters, expected PASS text, CI run/SHA and artifact ID.
4. Review reset, MMIO decode, bus faults, I2C timeout/stuck/stretching/arbitration scope, UART back-to-back/overrun/clear behavior, pending IRQ after MRET, parameter boundaries and synthesis warnings.
5. FPGA bring-up only if hardware becomes available and the optional path is selected.

No RTL was changed by this documentation refresh. A new CI run should validate the documentation/mirror guard after this commit.


## Current verified checkpoint — CI #766 (9 December 2026)

- Exact branch HEAD: `b246b493adbd95423d1c56f6987c233c6cf7c70e`.
- CI #766 run `48354218855`: completed/success; all seven jobs PASS.
- Icarus job `148482819253`: completed; exact log includes 54-entry ISA guard, 113 validation rows, 13 required files, RV32M/ALU/trap/CSR/FENCE/UART/I2C/IRQ and GCC G1/G2/G3 PASS markers.
- Artifacts: library snapshot `16310920111`; Icarus log `16309947782`; GCC G1 `16309807775`; GCC G2 `16310147524`; GCC G3 UART ISR `16308484759`. All were unexpired at the time of this audit; retain them before the recorded expiry.
- PR #17 remains Draft/Open/Not merged; base remains `feature/mmio-i2c-controller`.
- Requirement interpretation correction: PC control interface is a required deliverable in the registration form; it is not optional. The protocol/client/end-to-end test remain open.
- External IRQ contract is level-sensitive and synchronized in the core. Do not classify short-pulse capture as a defect unless the specification is deliberately expanded.
- The earlier stale statements in this document that GCC/ISR or PC-host are unverified/optional are superseded by this current section and the detailed evidence above.


## PC-control implementation — 9 December 2026

**Architecture decision:** use USB-to-UART as the PC transport; keep the CPU as the only I2C bus master. The PC cannot write arbitrary MMIO or drive bus pins. Protocol v1 defines SOF, version, command, sequence, payload length, CRC-16/CCITT-FALSE, bounded commands and status responses. Host software is under `host/rv32pc`; bare-metal firmware is under `firmware/pc_control`; the system-level UART/I2C test is `tb/tb_pc_control.sv`.

**Verification gate:** host framing tests, GCC firmware ELF/image audit and real CPU + UART pins + I2C sensor BFM regression have been added to the Icarus workflow. This feature remains **pending exact-head CI** until the updated run completes successfully. Physical USB-to-serial and sensor validation is separate and optional hardware work. Protocol v1 has no authentication; CRC is error detection only.
