# التقرير الهندسي المحدث — مشروع RISC-V RV32IM
**تاريخ التحقق:** 9 ديسمبر 2026  
**الفرع:** `audit/engineering-audit-2026-12-08`  
**Commit المختبر:** `2dc31d04d16394dd350f657a1956e92c41efcc78`  
**CI:** [#765 — 7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48347209799) — Run ID `48347209799`

## 1. الخلاصة التنفيذية

اجتازت الوظائف السبع في CI #765 على SHA المذكور. يشمل ذلك Icarus simulation، Verilator lint، Yosys structural check، formal CSA invariant، FPGA demo-system RTL simulation، DII tandem reference، وSail RVFI-DII reference.

المشروع يحتوي على نواة RV32IM/Zicsr single-cycle بعناصر ISA عددها 54 (40 RV32I و8 RV32M و6 Zicsr)، Machine-mode traps/interrupts، UART وI2C MMIO، واختبارات ذاتية التحقق. اجتاز بناء وتشغيل ثلاثة برامج C freestanding بواسطة GNU RISC-V GCC على RTL: G1 وG2 وG3.

## 2. أدلة GCC bare-metal

| المجموعة | نطاق الاختبار | نتيجة CI #765 |
|---|---|---|
| G1 | DMEM load/store، RV32M MUL/DIVU/REMU، UART polling | PASS؛ 13 UART bytes؛ 2,334 retired |
| G2 | I2C sensor BFM register read، DONE IRQ، W1C، MRET | PASS؛ sensor=0x5A؛ 15 UART bytes؛ 24,412 retired |
| G3 | UART RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN Machine ISR، RX read-clear، W1C، MRET | PASS؛ 7 traps؛ 17 UART TX bytes؛ 4,340 retired |

هذه نتائج تنفيذ على RTL simulation. G2 يستخدم sensor behavioral model، ولا يثبت حساساً مادياً. كما لا تثبت هذه النتائج وجود PC client أو physical UART.

## 3. ISA ومصفوفات التحقق

- ISA matrix: 54 entries؛ لا يضاف MRET إلى هذا العدد.
- RV32I: 40 تعليمة، تتضمن FENCE.
- RV32M: 8 تعليمات.
- Zicsr: 6 تعليمات.
- FENCE تنفذ conservative global ordering point ملائماً للنواة in-order single-cycle. FENCE.I غير مدعومة دون Zifencei.
- CI library guard: 13 required files، 113 validation rows، مزامنة CSV والروابط الداخلية.
- عدد validation rows لا يعني عدد ميزات مستقلة مكتملة.

## 4. المقاطعات

نجح اختبار simultaneous external + I2C DONE + UART RX، مع خدمة المصادر ومسح I2C W1C وقراءة UART DATA ثم MRET. الدليل يثبت السيناريوهات level/pending التي يغطيها الاختبار؛ لا يثبت التقاط نبضة external أقصر من دورة الساعة. يجب تحديد العقد المطلوب level أم pulse/edge قبل أي تعديل RTL.

UART ISR لم يعد فجوة مفتوحة: G3 يثبت RX وTX_DONE وأسباب الأخطاء المحددة أعلاه ضمن Machine ISR. تبقى مراجعة تغطية حالات إضافية قراراً لتحسين المتانة، لا نفياً للدليل الموجود.

## 5. مراجعة متطلبات الاستمارة

استمارة تسجيل مشروع التخرج 2026/2027 تسرد ستة مخرجات: RTL قابل للتركيب RV32IM، Machine interrupts، I2C وUART، testbenches/waveforms، C bare-metal عبر RISC-V GCC، ونموذج FPGA اختياري عند توفر العتاد. لا تسرد PC-host protocol/client كبند مستقل. لذلك لا يصنف PC-host كمتطلب إلزامي في هذه النسخة؛ يمكن إضافته فقط بتكليف مكتوب.

## 6. النواقص والقيود الصريحة

1. External IRQ pulse capture: مواصفة level مقابل pulse/edge لم تحسم؛ لا يوجد ادعاء بالتقاط نبضات قصيرة.
2. Platform capability discovery: `misa=0` مقصود وفق contract، لكن آلية descriptor/manifest بديلة تحتاج اعتماداً واختباراً.
3. Waveform catalog: يلزم فهرس موحد لملفات VCD وأوامر التشغيل والإشارات المهمة.
4. Robustness review: reset sequencing، MMIO decode، bus faults، I2C stuck/timeout/stretching، UART back-to-back، pending IRQ after MRET، parameter boundaries، synthesis warnings.
5. FPGA: لا توجد أدلة Quartus Fitter/TimeQuest/SOF أو board programming. هذا المسار اختياري ومشروط بالعتاد.

## 7. Artifacts CI #765

| الاسم | Artifact ID | SHA-256 |
|---|---:|---|
| project-risc-library-snapshot | 16307655786 | `03463a0cc1f6bb539042a8daa875e2a7f526336d0d8e92eb15782908979f5560` |
| iverilog-simulation-log | 16307835542 | `2f2bfbc2f08b100aff6655083d8157503dc7dbfe846b3e9932151840a8844334` |
| rv32im-gcc-baremetal-evidence | 16307870002 | `67223de933867829a1a8b14bb822e68a807f1084b61e37f2851fc9246dd270c7` |
| rv32im-gcc-baremetal-i2c-evidence | 16305254686 | `5e6ea187a94bd891f41447f4d59591cd64325f0a6fc522f21085fa799a86cafc` |
| rv32im-gcc-baremetal-uart-isr-evidence | 16307905025 | `81d96198c16ba2225bad75bbaf018f9f0a90781571b2d8afff40c788e1294869` |
| yosys-synthesis-reports | 16306621351 | Structural check only |
| fpga-demo-system-artifacts | 16306591383 | RTL simulation only |
| sail-rvfi-dii-reference-log | 16306327404 | Reference checks only |
| direct-dii-tandem-logs | 16305788947 | Reference checks only |

Expiry recorded by GitHub: 2027-03-09. Download and preserve artifacts before expiry.

## 8. القيود المنهجية

- Yosys structural check ليس Quartus Fitter.
- FPGA demo job هو RTL simulation وليس تشغيل لوحة.
- Formal CSA invariant يثبت invariant محدداً في مسار CSA، وليس formal proof شاملاً للمعالج.
- DII/Sail references ليست RISC-V ACT certification.
- لا يوجد ادعاء بتشغيل Questa GUI أو Quartus فعلياً ما لم يظهر ذلك في log.
- لا يوجد ادعاء بتشغيل حساس مادي.

## 9. نقطة الاستمرار

ابدأ بتحديد مواصفة external IRQ وبديل platform capability discovery، ثم أنشئ waveform/evidence catalog، ثم نفذ robustness tests محددة وأدخلها إلى CI. لا تغير ISA count أو CSR contract أو PC-host scope دون موافقة. لا تدمج PR #17 ولا تغير base branch.  
> **تنبيه تاريخي — تم استبدال هذا التقرير:** هذا الملف يسجل CI #765 على SHA `2dc31d04d16394dd350f657a1956e92c41efcc78`. التقرير الأحدث هو [REPORT_CI768_AR.md](REPORT_CI768_AR.md)، ويصحح خصوصاً قراءة متطلب PC: واجهة تحكم PC للتواصل مع المستشعرات منصوص عليها في الاستمارة الرسمية وهي متطلب أساسي مفتوح، وليست اختيارية. الحالة الأحدث CI #768 = 7/7 على SHA `f782fb7d3f1737bcd4a2551f41b5610437163af0`. احتفظ بهذا الملف كسجل تاريخي ولا تستخدمه كمرجع الحالة الحالية.

