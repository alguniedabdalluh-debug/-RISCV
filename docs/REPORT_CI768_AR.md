# التقرير الهندسي المحدث — مشروع التخرج RISC-V RV32IM
**تاريخ التحقق:** 9 ديسمبر 2026  
**الفرع:** `audit/engineering-audit-2026-12-08`  
**الرأس المختبر:** `f782fb7d3f1737bcd4a2551f41b5610437163af0`  
**GitHub Actions:** [CI #768 — 7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48357850397)  
**Run ID:** `48357850397`

> هذا التقرير هو التحديث الأحدث لتقرير CI #765. يحتفظ التقرير السابق كسجل تاريخي، لكن أي استنتاج متعارض بشأن PC-host أو حالة الاختبارات يجب أن يُقرأ وفق هذا التقرير ومتطلبات الاستمارة الرسمية. لا يعني نجاح CI #768 أن تغييرات توثيقية لاحقة قد اختُبرت؛ هذا التقرير يخص SHA أعلاه تحديداً.

## 1. الخلاصة التنفيذية
اجتازت الوظائف السبع في CI #768 على الرأس `f782fb7d3f1737bcd4a2551f41b5610437163af0`: Icarus simulation، Verilator lint، Yosys structural check، formal CSA invariant، FPGA demo-system RTL simulation، DII tandem reference، وSail RVFI-DII reference.

المشروع يضم نواة RV32IM/Zicsr single-cycle بعناصر ISA عددها 54 (40 RV32I + 8 RV32M + 6 Zicsr)، ومسارات Machine-mode traps/interrupts، وواجهتي UART وI2C عبر MMIO، وبيئة محاكاة ذاتية التحقق. تم بناء وتشغيل برامج C freestanding حقيقية باستخدام GNU RISC-V GCC على RTL.

## 2. ما الذي اختبره CI #768؟
| الوظيفة | النتيجة | حدود التفسير |
|---|---|---|
| iverilog-simulation | PASS | كل خطوات compile/run المسجلة اكتملت؛ يشمل core/ISA/CSR/traps/peripherals/GCC |
| verilator-lint | PASS | lint للملفات المحددة، وليس إثباتاً وظيفياً كاملاً |
| yosys-structural-check | PASS | generic structural/synthesis checks، وليس Quartus Fitter |
| formal-csa-invariant | PASS | invariant محدد لحفظ مجموع partial products في CSA؛ ليس formal proof للنواة |
| fpga-demo-system | PASS | RTL simulation/structural demo، وليس تشغيل لوحة فعلية |
| dii-tandem-reference | PASS | مقارنة ضمن نطاق DII adapter والـ events المدخلة |
| sail-rvfi-dii-reference | PASS | مقارنة RVFI-DII ضمن النطاق المحدد، وليست ACT certification |

## 3. أدلة Icarus التي ظهرت في سجل CI #768
- Trap/CSR:  
  `PASS: synchronous traps, misalignment, CSR read-only protection, MRET, vectored interrupt, and fetch-fault-over-interrupt priority`  
  سجل retirement monitor: 264 events (239 retired, 25 traps).
- External interrupt masking: مزامنة IRQ، MEIE/global masking، trap stacking، deassertion وMRET — PASS.
- Zicsr: العمليات الست، zero-source suppression، وقراءات CSR read-only — PASS.
- Machine counters: writable mcycle/minstret halves وread-only cycle/instret aliases — PASS.
- MIP permissions وmandatory machine CSRs وCSR write-intent — PASS.
- Memory access-fault: instruction/load/store faults وأولوية misalignment/illegal instruction — PASS.
- Decoder X-safety: 10,000 تعليمة عشوائية دون X/Z propagation أو fault side effects — PASS.
- FENCE: global ordering point وFENCE.TSO وreserved encodings، وFENCE.I illegal خارج Zifencei — PASS.
- Booth multiplier: 401,024 مقارنة signedness (100,256 operand pairs × 4 modes) — PASS.
- UART MMIO: 8N1 TX/RX، LSB-first، read-to-clear، overrun، framing error، glitch rejection، TX busy rejection، BAUD validation وIRQ/W1C — PASS.
- I2C master: START/repeated START/STOP، 7-bit address W/R، seeded writes، ACK/NACK، clock stretching، timeout recovery، IRQ W1C وmid-byte reset — PASS.
- CPU/I2C sensor integration، CPU UART polling، simultaneous external+I2C+UART RX interrupt service — PASS.
- GCC G1/G2/G3: كل بناء ELF32/RISC-V وتنفيذ C على core RTL اكتمل بنجاح كما في الجدول أدناه.

## 4. برامج GCC C bare-metal
| المجموعة | النطاق | النتيجة المسجلة في CI #768 |
|---|---|---|
| G1 | DMEM load/store، RV32M MUL/DIVU/REMU، UART polling | PASS؛ 13 UART bytes؛ 2,334 retired |
| G2 | I2C sensor behavioral BFM، START/WRITE/RESTART/READ/NACK/STOP، DONE IRQ/W1C/MRET | PASS؛ sensor=0x5A؛ 15 UART bytes؛ 24,412 retired |
| G3 | UART RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN Machine ISR، RX read-clear، W1C، MRET | PASS؛ 7 traps؛ 17 UART TX bytes؛ 4,340 retired |

إعداد GCC الموثق: `-march=rv32im_zicsr -mabi=ilp32` مع freestanding firmware. هذه أدلة بناء وتشغيل على RTL simulation، وليست إثبات تشغيل على لوحة أو UART مادي.

## 5. متطلبات المشروع الرسمية — تصحيح مهم
استمارة التسجيل الرسمية تنص على **واجهة تحكم PC للتواصل مع المستشعرات**، إضافة إلى UART للتصحيح ونقل البيانات. لذلك PC-control interface متطلب أساسي، وليس ميزة اختيارية. وجود UART MMIO أو نجاح UART ISR لا يثبت اكتمال واجهة PC.

الحالة الحالية:
- طبقة UART MMIO موجودة ومختبرة رقمياً.
- لا يوجد بعد protocol/frame/command/response specification معتمد.
- لا يوجد PC-side client أو host model رسمي موصول end-to-end إلى CPU/MMIO/I2C sensor model.
- يجب اعتماد عقد الرسائل والأوامر والاستجابات والأخطاء والمهل الزمنية قبل تنفيذ parser والعميل والاختبارات.

## 6. ISA ومصفوفات التحقق
- ISA matrix: 54 entries؛ 40 RV32I تشمل FENCE وECALL وEBREAK، و8 RV32M، و6 Zicsr.
- MRET مسار عودة من Machine trap وخارج عدد 54.
- FENCE.I غير مدعومة لأن Zifencei خارج النطاق.
- CI library guard: 13 required files و113 validation rows، مع تحقق مزامنة CSV وروابط README.
- 113 صف تحقق لا تعني 113 ميزة مستقلة مكتملة.
- لا توسعة للـ ISA count أو تغيير للمواصفة دون مراجعة وموافقة.

## 7. المقاطعات وحدود الإثبات
اختبار simultaneous external + I2C DONE + UART RX اجتاز خدمة المصادر ومسح I2C W1C وقراءة UART DATA ثم MRET. هذا يثبت سيناريوهات level/pending التي يغطيها الاختبار. لا يثبت التقاط نبضة external أقصر من دورة الساعة. يجب تحديد عقد external IRQ (level أم pulse/edge) قبل أي تغيير RTL؛ لا تنشئ event latch/FIFO بالتخمين.

## 8. فهرس الموجات والأدلة
سجل Icarus في CI #768 يؤكد إنشاء موجات VCD التالية:
- `build/trap_csr.vcd` — `tb/tb_trap_csr.sv`; trap/CSR/MRET/IRQ/fetch-fault priority.
- `build/fence.vcd` — `tb/tb_fence.sv`.
- `build/booth_radix4.vcd` — `tb/tb_booth_multiplier.sv`.
- `build/uart_mmio.vcd` — `tb/tb_uart_mmio.sv`.
- `build/i2c_master_mmio.vcd` — `tb/tb_i2c_master_mmio.sv`.
- `build/rv32_mmio_i2c_demo.vcd` — `tb/tb_rv32_mmio_i2c_demo_top.sv`.
- `build/cpu_uart_mmio.vcd` — `tb/tb_cpu_uart_mmio.sv`.
- `build/irq_source_concurrency.vcd` — `tb/tb_irq_source_concurrency.sv`.
- `build/c_baremetal_gcc.vcd` — G1.
- `build/c_baremetal_i2c_gcc.vcd` — G2.
- `build/c_baremetal_uart_irq_gcc.vcd` — G3.

الـ VCDs وسجلات الاختبار مرفوعة ضمن artifact `iverilog-simulation-log` (ID `16309283835`). لا يحدد هذا التقرير time windows أو signal-level interpretations قبل فتح ملفات VCD نفسها؛ يجب عدم اختلاق دورات أو توقيتات.

## 9. Artifacts CI #768
كل الآثار أدناه كانت غير منتهية الصلاحية عند الفحص، والانتهاء المسجل 2027-03-09:
| الاسم | Artifact ID | SHA-256 |
|---|---:|---|
| project-risc-library-snapshot | 16309523669 | `7e7b2ea16453ec68b3cddc0f78e7515a946b03d28d7dbfaa4bd9f60f50d9d3bb` |
| iverilog-simulation-log | 16309283835 | `a478f36af873ca4440261e2a4963ce2be0a5694a95cd7b616546b0e687d56dca` |
| rv32im-gcc-baremetal-evidence | 16310967873 | `c409ea5e1b43be3411f8d818205767578bb269eee97dffcb8c69da35d6685f02` |
| rv32im-gcc-baremetal-i2c-evidence | 16309268947 | `89504aac11fc2ab3fd5fc06a82bc2412826777c59bd8377f088a8f0fad9a4852` |
| rv32im-gcc-baremetal-uart-isr-evidence | 16309888468 | `e8e76cbdecf29608ae517d21e46f8083a09926ab46c2782f1736cfcccf3bc6cb` |
| yosys-synthesis-reports | 16312036206 | `050ff99f767b3c3b4a92b5ff1771b2edf60089c33f789201b6ed63b624935eeb` |
| fpga-demo-system-artifacts | 16311806719 | `db6fabcf897bd07f549d59df0eb716b91d1d614d0c1f495d229edd85ce1eea15` |
| sail-rvfi-dii-reference-log | 16310778132 | `9718dad33e94a3e64709a800e0c14be5cfa8a1acbe4e74740b7d4856697e3e76` |
| direct-dii-tandem-logs | 16309298718 | `23629592f4fb363013f120e7af7bd9d6c6dc428b730d03c504bc277e19e81935` |

## 10. النواقص والقيود
1. PC-control protocol/client/end-to-end: متطلب أساسي مفتوح.
2. Platform capability discovery: `misa=0` مقصود؛ descriptor/manifest بديل لم يعتمد بعد.
3. External IRQ short-pulse capture: غير مثبت، والعقد الحالي level-sensitive؛ لا تغيره قبل اعتماد المتطلب.
4. استكمال تحليل موجات VCD على مستوى الإشارات والنوافذ الزمنية.
5. مراجعة متانة إضافية: reset sequencing، MMIO decode/fault semantics، I2C stuck bus/arbitration حسب النطاق، UART back-to-back/overrun، pending IRQ بعد MRET، parameter boundaries.
6. لا يوجد Quartus Fitter/TimeQuest/SOF أو board programming أو sensor physical test. DE10-Lite والحساس المادي اختياريان ومشروطان بتوفر العتاد.

## 11. انضباط الفروع
PR #17 بقي Draft/Open/Not merged وقاعدته `feature/mmio-i2c-controller`. لا merge ولا تغيير base. هذا المستودع خاص بمشروع RV32IM 32-bit ولا يخلط بمشروع CPU 16-bit/14-instruction.
