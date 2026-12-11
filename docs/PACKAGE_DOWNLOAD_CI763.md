# حزمة مشروع RV32IM — CI #763

هذه صفحة التنزيل المرجعية للحزمة الكاملة التي أنتجها تشغيل CI #763 بعد تحديث المستودع.

## تنزيل الحزمة الكاملة

**افتح تشغيل GitHub Actions رقم 763:**
https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48343774940

من قسم **Artifacts** في صفحة التشغيل نزّل:

- `project-risc-library-snapshot` — Artifact ID: `16306205063`

هذه الحزمة هي لقطة المشروع الكاملة التي أنشأها workflow بعد التحقق: ملفات RTL وtestbenches وfirmware وscripts وdocs وملفات مكتبة مشروع RISC-V. حجم الملف المضغوط نحو 201 KB قبل إضافة تقرير الحالة المنفصل.

## نتائج التحقق على هذه اللقطة

- Commit: `70a13bf0527a60ad0aab402399817534f78e695b`
- CI #763: **7/7 jobs PASS**
- 13 ملف مكتبة مطلوباً.
- 54 تعليمة ISA: 40 RV32I (بما فيها FENCE) + 8 RV32M + 6 Zicsr.
- 113 صف تحقق.
- نسختا CSV متطابقتان وروابط README سليمة.
- G1/G2/G3 GCC C bare-metal اجتازت محاكاة RTL.

## تقرير الحالة

التقرير العربي محفوظ أيضاً داخل المستودع:
- [docs/REPORT_CI763_AR.md](REPORT_CI763_AR.md)

## حدود الدليل

هذه لقطة مصدرية وأدلة محاكاة وفحوص lint/structural/reference محددة. لا تدعي اختبار لوحة FPGA أو مستشعر مادي أو PC-host client. DE10-Lite والمستشعر المادي اختياريان ومشروطان بتوفر العتاد. PR #17 ما زال Draft/Open/Not merged.
