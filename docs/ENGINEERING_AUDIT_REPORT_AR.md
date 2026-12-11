> **تقرير تأسيسي تاريخي:** هذا التدقيق أُنجز قبل إدراج FENCE وتوسيع اختبارات I²C/UART. أي حديث هنا عن قائمة 53 أو عدد 39 RV32I أو غياب UART هو لقطة تاريخية لا الحالة الحالية. الحالة الحالية: 54 مدخلاً (40 RV32I تشمل FENCE + 8 RV32M + 6 Zicsr)، واجتاز رأس PR #17 `15e3f5ac80d77656c32b2e558b37bb8effb00e1c` تشغيل CI #728 بنتيجة 7/7. اختبار CPU-UART polling TX/RX أصبح ناجحاً؛ تبقى UART ISR، واجهة PC/بروتوكولها، وتطبيق C bare-metal عبر GCC. DE10-Lite والحساس الفعلي اختياريان. راجع `IMPLEMENTATION_STATUS.md` و`ISA_BASELINE.md` و`PROJECT_HANDOFF_2026-12-08.md`.

# التقرير الهندسي المرحلي — RISC-V 32-bit مع I2C MMIO

**تاريخ التدقيق:** 8 ديسمبر 2026  
**مستودع GitHub:** https://github.com/alguniedabdalluh-debug/-RISCV  
**فرع RTL محل التقييم:** `feature/mmio-i2c-controller`  
**Commit CI #671:** `4cad0633ea20a1fdc9f2eab4bcb1e8b1174295c7`  
**فرع التوثيق:** `audit/engineering-audit-2026-12-08`

## 1. النتيجة التنفيذية

وصل المشروع إلى مرحلة متقدمة من التحقق الرقمي على مستوى RTL. يضم التصميم نواة RISC-V بعرض 32-bit وبنية Single-Cycle، ووحدة ضرب Booth Radix-4، ومتحكم I2C Master عبر MMIO، ونظامًا تجريبيًا يربط المعالج بوحدة I2C ونموذج حساس افتراضي.

نجح تشغيل GitHub Actions رقم #671 في 7 وظائف من أصل 7 على commit المحدد. هذه النتيجة تثبت اجتياز الفحوص الموجودة في ذلك الـworkflow فقط.

**لم يثبت بعد:** تشغيل Questa في بيئة الفريق، Quartus Analysis & Synthesis/Fitter، TimeQuest، Fmax/slack، توليد SOF، برمجة لوحة FPGA، أو الاتصال بحساس مادي.

## 2. حماية النسخة المرجعية

جميع إضافات هذا التدقيق أُنشئت على الفرع `audit/engineering-audit-2026-12-08`. لم يتم تعديل `main` ولم يتم الدمج إليه. تبقى نسخة main مرجعًا ثابتًا، ويجب أن يستمر أي تطوير لاحق على فروع مستقلة، ولا يتم الدمج إلا بعد موافقة صريحة.

## 3. تعريف المعالج ونطاق ISA

المعالج بعرض 32-bit، ومكتوب SystemVerilog، ويعمل وفق بنية Single-Cycle. النطاق الحالي 53 تعليمة مختارة:
- 39 تعليمة من RV32I.
- 8 تعليمات من RV32M.
- 6 تعليمات من Zicsr.

تعليمة FENCE مستبعدة. وتعليمة MRET موجودة كتعليمة تحكم Machine إضافية ولا تدخل ضمن عدد 53. لذلك لا ينبغي وصف التصميم بأنه تنفيذ كامل لجميع RV32I/RV32IM، ولا توجد شهادة RISC-V ACT ضمن الأدلة.

تشمل بنية النواة PC، وملف السجلات x0–x31، وفك التعليمات والتحكم، ALU والفروع، load/store byte lanes، الضرب والقسمة/الباقي، Machine CSR، trap/interrupt، ومزامنة المقاطعة الخارجية.

## 4. وحدة Booth Radix-4

الملف: `rtl/rv32m_booth_radix4.sv`.

تستخدم الوحدة modified radix-4 Booth recoding مع partial products وشجرة ضغط carry-save ثم جمع نهائي. وتدعم signedness مستقلًا للمعاملين لتغطية MUL وMULH وMULHSU وMULHU.

تقرير CI يوثق 401,024 مقارنة مرجعية (100,256 زوج معاملات × أربعة أنماط signedness)، إلى جانب اختبار formal CSA invariant. هذه النتائج تغطي المتجهات المولدة والف invariant المحدد، ولا تمثل استنفادًا لجميع مدخلات 32-bit أو إثباتًا رسميًا كاملًا للمعالج.

## 5. متحكم I2C وMMIO

الملف: `rtl/i2c_master_mmio.sv`.

المتحكم Master أحادي المتحكم بعناوين 7-bit، مع مخارج open-drain (سحب LOW أو تحرير الخط دون قيادة HIGH push-pull)، ومزامنة ثنائية المراحل للمدخلات، وحالات START/Repeated START/STOP والقراءة والكتابة وACK/NACK وclock stretching مع timeout.

خريطة السجلات من القاعدة `0x40000000`:
| Offset | Register |
| --- | --- |
| +0x00 | CTRL |
| +0x04 | STATUS |
| +0x08 | TXDATA |
| +0x0C | RXDATA |
| +0x10 | CLKDIV |
| +0x14 | TARGET |
| +0x18 | CMD |
| +0x1C | IRQ_EN |
| +0x20 | IRQ_STATUS |

الأوامر الموثقة: START=1، STOP=2، WRITE=3، READ=4، عنوان الكتابة=5، عنوان القراءة=6. البت CMD[8] يحدد ACK بعد القراءة، وحالات المقاطعة sticky مع مسح W1C وفق واجهة السجلات.

لا يوجد إثبات لدعم multi-controller arbitration أو 10-bit addressing أو slave mode أو FIFO/DMA أو SMBus PEC. كما لا ينبغي مساواة timeout recovery بآلية bus-clear كاملة.

## 6. تكامل CPU / I2C / Sensor BFM

الـtop: `rtl/rv32_mmio_i2c_demo_top.sv`. يربط المعالج بذاكرة تعليمات وبيانات وفك عناوين MMIO ومتحكم I2C.

سيناريو التكامل يشغّل firmware من 66 تعليمة. نموذج الحساس BFM يستخدم العنوان 7-bit `0x50`، ويعيد `0x5A` عند قراءة السجل `0x02`. الاختبار يوثق وصول القيمة إلى x5، ثم Machine External Interrupt بقيمة `mcause=0x8000000B`، ومسح الحالة عبر W1C، والعودة بواسطة MRET.

هذا تحقق behavioral في testbench وليس توصيلًا بحساس فعلي. كما أن pull-up المثالي في المحاكاة لا يثبت الجوانب الكهربائية للناقل.

## 7. نتائج CI #671

رابط التشغيل: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47953609231

الوظائف السبع الناجحة:
1. Icarus simulation.
2. FPGA demo system.
3. Verilator lint.
4. Yosys structural check.
5. Formal CSA invariant.
6. DII tandem reference.
7. Sail RVFI-DII reference.

تشمل الفحوص اختبارات full-core لـRV32I ALU وRV32M، و401,024 مقارنة signedness للمضاعف، و10,000 حالة decoder fuzz، واختبارات I2C موجهة وعشوائية تتناول START/Repeated START/STOP وACK/NACK وclock stretching وtimeout وW1C وBUSY write rejection وreset mid-byte.

نتائج Yosys بنية عامة وليست أرقام موارد FPGA من Quartus. ولا يجوز عرضها كأعداد ALM/LAB أو توقيت فعلي.

## 8. التحذيرات المعروفة

- Icarus أظهر تشخيصات حساسية `@*` مرتبطة بمصفوفات partial products وCSA؛ لا تعني وحدها وجود latch.
- ظهر تحذير `$readmemh` لأن firmware يحتوي 66 كلمة بينما ROM مجالها 128 كلمة. نجح الاختبار، لكن ينبغي توثيق تهيئة بقية ROM أو تعديلها مع regression.
- واجهة الذاكرة تعتمد قراءة combinational، وقد تتطلب تقييمًا خاصًا عند استخدام BRAM ذات خرج مسجل.
- لا توجد تقارير Fitter أو TimeQuest أو Fmax/slack أو SOF أو اختبار لوحة.

## 9. خطة العمل التالية

1. تشغيل testbenches في Questa Intel FPGA Edition أو ModelSim المتوافق وحفظ transcript وWLF/VCD.
2. معالجة تحذير طول firmware/ROM واختبار regression.
3. توسيع اختبارات I2C، خصوصًا bus stuck-low وتسلسل الأوامر وreset أثناء bus active.
4. اختيار FPGA board/device والحساس وتحديد مستويات الجهد والـpinout والساعة وreset.
5. إعداد open-drain bidirectional wrapper وQSF/SDC خاصين باللوحة.
6. تنفيذ Quartus Analysis & Synthesis ثم Fitter وTimeQuest، وحفظ utilization وFmax/slack.
7. توليد SOF وبرمجة اللوحة واختبار حساس فعلي وقياس SCL/SDA.

## 10. الملفات المرافقة

- `quartus_simulation/README_AR.md`: تعليمات تشغيل Questa وفتح Quartus.
- `quartus_simulation/quartus/RISCV_I2C_Demo.qpf`: ملف مشروع Quartus.
- `quartus_simulation/quartus/RISCV_I2C_Demo.qsf`: إعدادات محايدة عن الجهاز.
- `quartus_simulation/sim/questa/*.do`: scripts تشغيل الاختبارات.
- `docs/ARCHITECTURE_DIAGRAMS_AR.md`: مخططات Mermaid للمعمارية ومسار البيانات وFSM وتسلسل الحساس.
- `docs/AUDIT_SNAPSHOT_AR.md`: ملخص سريع لحالة التدقيق.

**تنبيه:** ملفات Questa وQuartus أُضيفت لتكون نقطة انطلاق قابلة للمراجعة. لم يتم تشغيل Questa أو Quartus في هذه الجلسة، لذلك لا توجد نتائج simulation جديدة أو synthesis جديدة من الأدوات المذكورة.
