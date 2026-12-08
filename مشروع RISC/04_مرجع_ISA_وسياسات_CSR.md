# 04 — مراجع RISC-V وسياسات CSR وحدود المطابقة

## 1. المراجع المعيارية

أُعيد فحص المكتبة الرسمية بتاريخ 7 ديسمبر 2026، وما زالت تعرض v20260120 كإصدارها الحالي المصادق عليه لـUnprivileged وPrivileged. لذلك يثبت المشروع baseline إلى RISC-V Ratified Specifications Library v20260120:

- [Volume I — Unprivileged Architecture](https://docs.riscv.org/reference/isa/v20260120/unpriv/unpriv-index.html)
- [Volume II — Privileged Architecture](https://docs.riscv.org/reference/isa/v20260120/priv/priv-index.html)
- [Machine-Level ISA 1.13](https://docs.riscv.org/reference/isa/priv/machine.html)

إصدارات وحدات ISA المرجعية ذات الصلة:
- RV32I 2.1 — Ratified.
- M 2.0 — Ratified.
- Zicsr 2.0 — Ratified.
- Machine ISA 1.13 — Ratified.

ظهرت إصدارات وسيطة أحدث من Unprivileged manual في 2026، لكنها لا تغيّر أرقام الإصدارات المعتمدة هنا للوحدات RV32I/M/Zicsr؛ لا نستبدل مرجعًا معياريًا ratified بإصدار وسيط دون مراجعة رسمية. يمكن مراجعة [الإصدار الوسيط 20260915](https://riscv-specs.timhutt.co.uk/spec/riscv-isa-release-8b88a34-2026-09-15/riscv-spec.html) للعلم، لا باعتباره baseline جديدًا للمشروع.

## 2. لماذا MISA تقرأ صفرًا؟

Machine ISA 1.13 يذكر أن misa يجب أن يكون قابلًا للقراءة، ويمكن إرجاع صفر للدلالة على أن سجل misa غير منفذ، وعندها لا يستنتج البرنامج القدرات من misa بل يستخدم آلية أخرى. لذلك تصميم المشروع يعيد صفرًا ويقبل الكتابة كـWARL write ignored.

المصدر: [Machine ISA — misa register](https://docs.riscv.org/reference/isa/priv/machine.html).

## 3. Machine ID وmconfigptr

- mvendorid، marchid، mimpid يمكن أن تعيد صفرًا للدلالة على أن قيمة المعرف غير منفذة أو أن التنفيذ غير تجاري.
- mhartid يجب أن يكون قابلًا للقراءة؛ القيمة صفر مناسبة لهذا hart واحد.
- mconfigptr يجب أن يكون منفذًا، ويمكن أن يعيد صفرًا إذا لم توجد بنية configuration data structure منشورة؛ السجل read-only.

المصدر: [Machine ISA 1.13 — CSRs](https://docs.riscv.org/reference/isa/priv/machine.html).

## 4. حدود CSR والامتيازات

النواة Machine-only. لا تشتمل على S/U أو delegation أو mcounteren/supervisor timer أو PMP. لذلك لا نصف المجموعة بأنها تطبيق كامل لكل Machine ISA optional features أو كل Zicntr.

### العدادات

توجد machine counters:
- mcycle/mcycleh.
- minstret/minstreth.

وتوجد user counter shadows:
- cycle/cycleh.
- instret/instreth.

وجود هذه السجلات المحددة لا يعني تنفيذ time/timeh أو جميع hpmcounter CSR أو Zicntr بالكامل.

### المقاطعة

- MEIP bit 11 من مدخل ext_irq بعد مزامنة مرحلتين.
- MEIE bit 11 في mie.
- MIE global bit 3 في mstatus.
- لا يوجد software interrupt أو timer interrupt أو PLIC/IMSIC.
- المصدر يجب أن يبقي طلبه حتى تتم خدمته، ويزيل المستوى قبل MRET لتجنب إعادة الدخول.

## 5. حدود ISA المطابقة

المصفوفة الحالية للمشروع تحتوي 54 مدخلاً: 40 من RV32I (وتشمل FENCE)، و8 من RV32M، و6 من Zicsr. MRET إضافة privileged للعودة من Machine trap/interrupt وهي خارج العدد 54. FENCE.I غير مدعومة لأنها من Zifencei خارج النطاق. لا يصح وصف المشروع بأنه حاصل على RISC-V ACT certification أو بأنه تنفيذ كامل لكل privileged architecture/optional CSR features أو لكل متطلبات بيئة التنفيذ؛ نجاح المصفوفة والاختبارات لا يساوي شهادة امتثال رسمية.

## 6. سياسة مراجعة أي اختلاف معياري

1. ابدأ بمصدر RISC-V ratified المناسب للإصدار.
2. سجل الفصل/الفقرة/القاعدة التي تتعلق بالسلوك.
3. حدّد هل القاعدة MUST أو MAY أو WARL أو implementation-defined.
4. حوّل القاعدة إلى directed test أو assertion.
5. إن تعذر المقارنة بـSail بسبب اختلاف execution environment، وثّق الاختلاف ولا تسمّه خطأً في المرجع.
6. حدّث `ISA_BASELINE.md` ومصفوفة الاختبارات مع SHA الذي اجتاز CI.
