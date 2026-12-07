# مكتبة مشروع RISC

## Latest exact-head verification update — 2026-12-07

GitHub Actions [run #47923474765](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47923474765) completed **7/7 success** on exact SHA `fa797a5b2a6099cdf08cff766345f6ced8416cc8` in branch `feature/formal-csa-probe-fix`.

All jobs passed: Icarus simulation, Verilator lint, FPGA demo, Formal CSA invariant, direct DUT/Sail DII tandem, Yosys structural check, and Sail RVFI-DII replay. The formal job was corrected to use FORMAL-only packed output probes for the 17 Booth partial products and final two CSA rows. The Yosys SMTBMC log reports `Status: PASSED` without the prior unsupported hierarchical-array warnings.

This is still bounded verification. The formal assertion proves the modular sum-preservation property of the CSA reduction tree only; it does not prove Booth recoding correctness, complete multiplier equivalence, full-core formal equivalence, Quartus fit, timing closure, or board operation. Draft PR [#15](https://github.com/alguniedabdalluh-debug/-RISCV/pull/15) is open and unmerged.


**تاريخ إعداد/آخر تدقيق الحزمة:** 7 ديسمبر 2026  
**المستودع:** [alguniedabdalluh-debug/-RISCV](https://github.com/alguniedabdalluh-debug/-RISCV)  
**فرع المكتبة:** `feature/compact-memory-validation`  
**نطاق المعالج المعتمد:** RISC-V، 32-bit، Single-Cycle، SystemVerilog، وعدد 53 تعليمة محددة.

## ما الذي تحتويه المكتبة؟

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
| [مصفوفة التعليمات](مصفوفة_التعليمات_53.csv) | نسخة مستقلة قابلة للقراءة من قائمة التعليمات الـ53 |
| [مصفوفة التحقق](مصفوفة_التحقق.csv) | 85 بند تحقق مع الحالة والأدلة والقيود |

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
