# مكتبة مشروع RISC

## تحديث RV32I — إضافة FENCE (مرشح بانتظار CI)

أضيفت FENCE إلى مجموعة RV32I بعد اكتشاف غيابها من المصفوفة السابقة. الملف المحدّث يحتوي 54 تعليمة: 40 RV32I (تشمل FENCE) + 8 RV32M + 6 Zicsr؛ MRET خارج العدد. يوجد اختبار مستقل يغطي FENCE/FENCE.TSO والحقول المحجوزة وFENCE.I غير المدعومة. لا تعتبر الإضافة مقبولة قبل نجاح CI على SHA التعديل.

استخدم [مصفوفة التعليمات 54](مصفوفة_التعليمات_54.csv) و[testbench](../tb/tb_fence.sv).


## أحدث رأس للمستودع — CI #671 نجاح 7/7

الرأس الذي اجتاز الاختبار: `4cad0633ea20a1fdc9f2eab4bcb1e8b1174295c7` على الفرع `feature/mmio-i2c-controller`  
GitHub Actions #671: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47953609231

اجتازت الوظائف السبع: Icarus وVerilator strict lint وYosys وFPGA demo simulation وFormal CSA وDII/Sail وSail RVFI-DII. سجل Icarus يؤكد مصفوفة 53 تعليمة (39/8/6)، و102 صف تحقق، واجتياز حارس المكتبة، واختبار I2C المستقل، وتوليد برنامج 66 تعليمة، وتكامل CPU/MMIO/I2C مع نموذج حساس أعاد القيمة 0x5A إلى x5 وخدمة المقاطعة ISR/W1C/MRET.

**تنبيه حالة الفروع:** إضافة I2C موجودة في فرع التطوير وليست مدمجة في `main`. آخر تغيير RTL اجتاز CI #626 على SHA `7bba5171672f4875fdb07d5ea5f517ccdcbff67a`؛ أما CI #671 فيتحقق من رأس التوثيق/المكتبة الأحدث دون تغيير RTL. لا توجد حتى الآن نتائج Quartus Fitter/TimeQuest أو ملف SOF أو تجربة لوحة/حساس مادي.

التقرير العربي الكامل: [ENGINEERING_AUDIT_2026-12-08_AR.md](../docs/ENGINEERING_AUDIT_2026-12-08_AR.md).

## أحدث تحقق لفرع التدقيق — PR #17 / CI #700 نجاح 7/7

الرأس المختبر: `4a1315b6e971838289a1d282456fe4ad5accf5f4` على `audit/engineering-audit-2026-12-08`  
GitHub Actions #700: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971177199  
تحقق مزامنة الوثائق على الرأس `803fe1ef42c3f422219e9619517edf2aa17ab82f`: CI #701 — 7/7 PASS: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971708245  
الطلب: [PR #17 — Draft](https://github.com/alguniedabdalluh-debug/-RISCV/pull/17)، والهدف `feature/mmio-i2c-controller`، وليس `main`.

الإصلاحات الجديدة:
- حساب المقسّم الافتراضي بالتقريب للأعلى لمنع زيادة تردد SCL عن الهدف في نسب الساعة غير الصحيحة.
- فصل عدد كلمات Firmware المحمّلة (66) عن سعة ROM (128)، وإزالة تحذير ملف $readmemh القصير مع إبقاء بقية الكلمات NOP.
- اختبار timeout أثناء نقل عنوان نشط، والتحقق من تحرير الخطوط، W1C، واستعادة START/STOP.
- إضافة اختبار نسب CLK_HZ/I2C_HZ: 50MHz/400kHz و50MHz/100kHz و1MHz/100kHz.

CI اجتاز 7/7 وظائف: Icarus، Verilator، Yosys، FPGA demo simulation، Formal CSA، Direct DII/Sail، وSail RVFI-DII. لا تزال هذه أدلة رقمية محدودة، وليست تحقق Questa أو Quartus Fitter/TimeQuest أو SOF أو لوحة/حساس فعلي.

التفاصيل: [سجل إصلاحات I2C](../docs/ENGINEERING_CHANGELOG_2026-12-08_I2C.md)، [واجهة I2C](../docs/I2C_MMIO_INTERFACE.md)، [التسليم الرئيسي](../docs/PROJECT_HANDOFF_2026-12-08.md).


## آخر تحقق لرأس RTL — 8 ديسمبر 2026 — نجاح 7/7

الفرع: `feature/mmio-i2c-controller`  
SHA المطابق: `7bba5171672f4875fdb07d5ea5f517ccdcbff67a`  
GitHub Actions: [التشغيل #626](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47941355536)

اجتازت الوظائف السبع: Icarus، وVerilator strict lint، وFPGA demo، وFormal CSA، وDII/Sail، وYosys، وSail RVFI-DII.

**إضافة هذه المرحلة:** متحكم I2C MMIO، وناقل بيانات داخل CPU، ونموذج حساس بسجلات، وبرنامج Firmware يقرأ العنوان 0x50 والسجل 0x02 ويستعيد القيمة 0x5A، ثم يعالج مقاطعة Machine عبر ISR/W1C/MRET. اختبارات الطرفية تشمل START/Repeated START/STOP، عنواني 0xA0/0xA1، ACK/NACK، Clock Stretching، Timeout، 16 بايتاً عشوائياً ببذرة C0FFEE17، byte strobes، حماية الإعدادات أثناء المعاملة، وReset أثناء نقل بايت.

هذا إثبات محاكاة رقمية مع Sensor BFM، وليس تجربة حساس فعلي أو توليف/برمجة لوحة FPGA. التفاصيل الكاملة في [الملف 09](09_I2C_MMIO_والتكامل_والحدود.md) و[تقرير التسليم الرئيسي](../docs/PROJECT_HANDOFF_2026-12-08.md).

## ما الذي تحتويه المكتبة؟

- [09 — وحدة I2C MMIO والتكامل والحدود](09_I2C_MMIO_والتكامل_والحدود.md)
- [التقرير الرئيسي للتسليم ومتابعة جلسة جديدة](../docs/PROJECT_HANDOFF_2026-12-08.md)
- [مرجع واجهة I2C التفصيلي](../docs/I2C_MMIO_INTERFACE.md)

| الملف | المحتوى |
|---|---|
| [01 — تعريف المشروع والنطاق](01_تعريف_المشروع_والنطاق.md) | المتطلبات الثابتة، عدد التعليمات، وما يدخل/لا يدخل في المشروع |
| [02 — المعمارية والواجهات](02_المعمارية_والواجهات.md) | مسار البيانات، السجلات، ALU، Booth، الذاكرة، CSR، الاستثناءات والمقاطعات |
| [03 — التحقق والمحاكاة](03_التحقق_والمحاكاة_والنتائج.md) | نتائج CI بالأرقام، أدوات الاختبار، مستوى الإثبات وحدوده |
| [04 — مرجع ISA والسياسات](04_مرجع_ISA_وسياسات_CSR.md) | المراجع الرسمية، إصدار المواصفات، سياسة Machine CSRs وحدود المطابقة |
| [05 — مخاطر FPGA وخطة الإكمال](05_مخاطر_FPGA_وخطة_الإكمال.md) | تعارض الذاكرة غير المتزامنة، قرار FPGA، Quartus، واختبارات اللوحة |
| [06 — سجل التدقيق والقرارات](06_سجل_التدقيق_والقرارات.md) | سجل ما فُحص، القرارات، الأخطاء التي عولجت، والعناصر المفتوحة |
| [07 — المراجع الرسمية](07_المراجع_الرسمية_والمصادر.md) | مواصفات RISC-V الرسمية، أدلة Intel، مصادر اللوحات، أدوات التحقق |
| [08 — قرار الذاكرة المنطقية المضغوطة](08_قرار_الذاكرة_المنطقية_المضغوطة.md) | ذاكرة عرض 64 كلمة وتوجيهها إلى logic مع الحفاظ على Single-Cycle |
| [مصفوفة التعليمات](مصفوفة_التعليمات_54.csv) | نسخة مستقلة قابلة للقراءة من قائمة التعليمات الـ53 |
| [مصفوفة التحقق](مصفوفة_التحقق.csv) | 102 بند تحقق مع الحالة والأدلة والقيود (بما فيها 16 بنداً لوحدة I2C والتكامل) |

## أحدث مصفوفة تحقق

أصبحت المصفوفة 102 بنداً؛ أضيفت 16 حالة تحقق لوحدة I2C/MMIO والحساس الافتراضي، وجميعها مسجلة بنتيجة CI #626 على رأس RTL المحدد. الحالات المادية واللوحة الفعلية ما زالت غير منفذة.

## تحديث ذاكرة FPGA المصغرة

الفرع `feature/compact-memory-validation` يضيف 64-word ROM/RAM مع `romstyle/ramstyle=logic` ويحافظ على نموذج DII ذي 64 KiB. اجتاز التغيير CI exact-head #568 بنتيجة 7/7 على SHA `3a97bb1f9a8ffc3bb017487dde41c930c82a4565`. راجع [قرار الذاكرة](08_قرار_الذاكرة_المنطقية_المضغوطة.md) و[ADR-003](../docs/ADR-003_COMPACT_ASYNC_LOGIC_MEMORIES.md).

## حالة التحقق الأحدث

**حالة CI: ناجح 7/7**

آخر تشغيل موثق وناجح هو [GitHub Actions #47876573865](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47876573865)، على SHA:
`3a97bb1f9a8ffc3bb017487dde41c930c82a4565`، بنتيجة **7/7**.

نتائج الاختبارات التي ظهرت صراحة في سجل التشغيل:

- 190,000 نتيجة ALU على المعالج الكامل: 10,000 متجه لكل عملية من عمليات R-type العشر وI-type التسع.
- 100,000 نتيجة RV32M على المعالج الكامل: 12,500 زوج مدخلات لكل عملية من العمليات الثماني.
- 10,000 تعليمة عشوائية لفحص known-state/decoder fuzz، دون X/Z في الإشارات والحالة التي يراقبها الاختبار.
- 401,024 مقارنة حسابية مستقلة لوحدة Booth.
- 26,238 حدث تعليمة مطابق بين DUT وSail في حملة DII المباشرة.
- 1,024 عملية store/load على عناوين كلمات فريدة وبيانات فريدة عبر صفحات الذاكرة الست عشرة.
- 2,048 زوج معاملات لاختبار شروط التفرع الستة، مع تحقق taken وnot-taken لكل شرط.
- 2,058 حدثًا في اختبار EndOfTrace وإعادة التهيئة.

- تأكد مولّد DII/Sail آليًا من وجود ترميزات التعليمات الـ53 المختارة كلها داخل stream المقارنة، مع اختبار MRET بصورة منفصلة.
- حارس سلامة المكتبة تحقق من 11 ملفاً، والمصفوفتين ذواتي 53 و85 صف بيانات، وروابط README الداخلية.

نجاح هذه الاختبارات يعني نجاح الحملات المحددة فقط؛ لا يعني إثباتًا رسميًا كاملاً للمعالج أو شهادة RISC-V أو اكتمال FPGA الفيزيائي.

## ملفات المصدر المرجعية في المستودع

- [تقرير التدقيق العربي الشامل للمكتبة](../docs/PROJECT_DEEP_AUDIT_AR.md)
- [مرجع المصادر والمواد الأصلية](../docs/SOURCE_AND_VERIFICATION_STATUS.md)

- [RTL الأساسي](../rtl/rv32im_zicsr_singlecycle_core.sv)
- [وحدة Booth](../rtl/rv32m_booth_radix4.sv)
- [FPGA demo top](../rtl/rv32_fpga_demo_top.sv)
- [حارس قائمة التعليمات الـ53](../scripts/check_instruction_matrix.py)
- [حارس سلامة مكتبة مشروع RISC وتزامن مصفوفتَي CSV](../scripts/check_risc_library.py)
- [مصفوفة التعليمات الأصلية](../docs/INSTRUCTION_MATRIX_53.csv)
- [مصفوفة التحقق الأصلية](../docs/VALIDATION_TEST_MATRIX.csv)
- [ADR-002: توافق الذاكرة مع FPGA](../docs/ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md)

## حالة المراجعات

- [PR #8](https://github.com/alguniedabdalluh-debug/-RISCV/pull/8): تدعيم CSR وعدادات الآلة.
- [PR #10](https://github.com/alguniedabdalluh-debug/-RISCV/pull/10): توسيع فحص الذاكرة بمقارنة Sail.
- [PR #11](https://github.com/alguniedabdalluh-debug/-RISCV/pull/11): اختبار قناع MEIE وMIE.
- [PR #12](https://github.com/alguniedabdalluh-debug/-RISCV/pull/12): اختبارات ALU وRV32M وdecoder fuzz والتوثيق.

جميع هذه الطلبات ما زالت Draft وغير مدمجة حتى وقت إعداد هذه المكتبة. ملفات المكتبة العشرة موجودة: سبعة أدلة موضوعية، وREADME فهرسي، ومصفوفتا CSV داخل هذا المجلد؛ تم التحقق من وجودها وبنية مصفوفتَي CSV. [Issue #13](https://github.com/alguniedabdalluh-debug/-RISCV/issues/13) يتتبع عائق توافق الذاكرة غير المتزامنة مع ذاكرة FPGA المدمجة. وثُبت أن القيد ينطبق على M9K في كل من MAX 10 وCyclone IV، كما أن DE0-Nano تظهر حاليًا Out of Stock حتى تاريخ التوفر المعلن 15 يناير 2027؛ راجع Issue #13 وADR-002 قبل أي قرار شراء.
