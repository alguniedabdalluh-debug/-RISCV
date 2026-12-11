# أحدث لقطة حالة — 11 ديسمبر 2026

- فرع التدقيق الحالي: \`audit/engineering-audit-2026-12-08\` — رأس التحديث الوثائقي والحزمي الحالي \`8e6fcd3bd3554d90bc561a0aaa37aa80a1fedc75\`.
- مرجع أدلة RTL/المحاكاة الرقمية: \`f8c6b1117a7f2226f78e0a3d5af4131f2695ad71\`، CI #807: سبع وظائف ناجحة من سبع، بما فيها Icarus وVerilator وYosys وCSA invariant وDII/Sail وFPGA demo.
- مصفوفة ISA: 54 مدخلاً (40 RV32I بما فيها FENCE + 8 RV32M + 6 Zicsr). مكتبة المشروع: 13 ملفاً مطلوباً و117 صف تحقق.
- أضيف فاحص ساكن لمشروعي Quartus، ومسار top-level \`IMEM_INIT_FILE\` لصورة ROM في المشروع المتداخل، وأدوات أرشفة ZIP تحتفظ بأسماء UTF-8 وتختبر ثبات البناء.
- أضيف workflow لبناء حزمة إصدار من نفس تشغيل CI بعد نجاح كل وظائف التحقق، مع سجلات Icarus وموجاته وmanifest وSHA-256.
- تقدير إكمال التصميم الرقمي الموزون: **92.3%**؛ المنهجية التفصيلية في \`docs/PROJECT_PROGRESS_AND_EXECUTION_PLAN_AR_2026-12-11.md\`.
- **لم يثبت تشغيل Questa الفعلي أو Quartus Analysis & Synthesis/Fitter/TimeQuest** في هذه اللقطة. نتائج Icarus/VCD/FST ليست Questa/WLF.
- \`main\` لم يُستهدف بأي commit في هذه المهمة؛ وPR #17 بقي Draft/Open/Not merged وقاعدته ليست \`main\`.

[تقرير التقدم والخطة التفصيلية](../docs/PROJECT_PROGRESS_AND_EXECUTION_PLAN_AR_2026-12-11.md) · [CI #807](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48445295494)

> الأقسام الأقدم أدناه تاريخية؛ اعتمد هذه اللقطة والتقرير المؤرخ 11 ديسمبر 2026 عند التعارض.

---

# مكتبة مشروع التخرج — معالج RISC-V RV32IM (32-bit)

هذه المكتبة مخصصة حصرياً لمشروع التخرج المعتمد على معمارية RISC-V RV32IM بعرض 32 بت. لا تحتوي هذه المكتبة على مواصفات أو أدلة مشروع المعالج الآخر ذي 16 بت و14 تعليمة، ويجب إبقاء المشروعين منفصلين.

## أحدث حالة موثقة

- التاريخ: 9 ديسمبر 2026.
- فرع التدقيق: `audit/engineering-audit-2026-12-08`.
- آخر رأس اجتاز CI كاملاً (RTL + مكتبة): `1cd884c50cadc5cd65300092da6a8c3e23f579da`، CI #760 — **7/7 PASS**.
- آخر تغيير RTL وظيفي: `b7553ae2921cbff50ad063b47a86a230ec1375f3` (fetch-fault-over-MEI policy)؛ اختبار التزامن المصحح في `15e3f5ac80d77656c32b2e558b37bb8effb00e1c`.
- سجل Icarus في CI #760 يؤكد PASS FENCE وUART MMIO وCPU/MMIO/I²C/الحساس/المقاطعة وCPU UART polling، وبرامج GCC C الثلاثة G1/G2/G3، واختبار تزامن external+I²C+UART RX.
- طلب PR #17 ما زال Draft وغير مدمج؛ لا تنسب هذا الرأس إلى `main`.
- مصفوفة ISA: **54 مدخلاً** = 40 RV32I (تشمل FENCE) + 8 RV32M + 6 Zicsr. MRET خارج العد، وFENCE.I غير مدعوم لأنه من Zifencei.

## فهرس المكتبة

1. [تعريف المشروع والنطاق](01_تعريف_المشروع_والنطاق.md)
2. [المعمارية والواجهات](02_المعمارية_والواجهات.md)
3. [التحقق والمحاكاة والنتائج](03_التحقق_والمحاكاة_والنتائج.md)
4. [مرجع ISA وسياسات CSR](04_مرجع_ISA_وسياسات_CSR.md)
5. [مخاطر FPGA وخطة الإكمال](05_مخاطر_FPGA_وخطة_الإكمال.md)
6. [سجل التدقيق والقرارات](06_سجل_التدقيق_والقرارات.md)
7. [المراجع الرسمية والمصادر](07_المراجع_الرسمية_والمصادر.md)
8. [قرار الذاكرة المنطقية المضغوطة](08_قرار_الذاكرة_المنطقية_المضغوطة.md)
9. [I²C MMIO والتكامل والحدود](09_I2C_MMIO_والتكامل_والحدود.md)
10. [UART MMIO والتحقق](10_UART_MMIO_والتحقق.md)
11. [مصفوفة التعليمات ذات 54 مدخلاً](مصفوفة_التعليمات_54.csv)
12. [مصفوفة التحقق والاختبارات](مصفوفة_التحقق.csv)

## حالة المتطلبات الحرجة

| المتطلب | الوضع |
|---|---|
| RV32I + RV32M RTL | موجود، وFENCE أضيفت واجتازت CI #712 |
| Machine-mode interrupt | مسار CPU/I²C وUART RX/TX_DONE/error ISR وتزامن المصادر المستمرة مثبت بالمحاكاة |
| I²C | تكامل رقمي مع Sensor BFM ناجح |
| UART | اختبار الوحدة وCPU polling وGCC C Machine ISR لأسباب RX/TX_DONE/error وتزامن مصادر IRQ ناجحة بالمحاكاة |
| PC host interface | لم يحدد البروتوكول بعد |
| Bare-metal C عبر RISC-V GCC | G1/G2/G3: بناء GNU GCC وتنفيذ C على RTL ناجح في CI #760 |
| FPGA/حساس مادي | اختياري وفق الاستمارة، ولم ينفذ |

## أحدث أدلة CI #760\n\n- التشغيل: [CI #760 — 7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48340964873).\n- الرأس: `1cd884c50cadc5cd65300092da6a8c3e23f579da`.\n- حارس المكتبة: 13 ملفاً، 54 تعليمة، 113 صف تحقق، تطابق CSV، وروابط README سليمة.\n- G3: سبع خدمات Machine ISR، RX read-clear، W1C، 17 بايت TX، 4340 تعليمة متقاعدة. Artifact: `16301534746`.\n- لقطة المكتبة المرفوعة في CI: artifact `project-risc-library-snapshot`، ID `16303817324`.\n\n## وثائق الحالة المرجعية

تظل وثائق الجذر هي مصادر الحالة المعتمدة:
- `docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md`
- `docs/IMPLEMENTATION_STATUS.md`
- `docs/PROJECT_HANDOFF_2026-12-08.md`
- `docs/ISA_BASELINE.md`
- `docs/UART_MMIO_INTERFACE.md`

يتم نسخ مصفوفتَي ISA والتحقق إلى هذه المكتبة، ويجب إبقاء النسختين متطابقتين. يفحص `scripts/check_risc_library.py` وجود الوثائق والروابط وتطابق CSV.
