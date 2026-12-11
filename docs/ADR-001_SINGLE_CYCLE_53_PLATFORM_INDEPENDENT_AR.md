# ADR-001 — معمارية Single-Cycle، نطاق ISA الحالي 54 تعليمة، وفصل المنصة

- الحالة: القرار المعماري الأساسي مستمر، وتحديث ISA أدخل FENCE بعد النسخة التاريخية الأولى.
- تاريخ القرار الأصلي: 1 ديسمبر 2026.
- آخر تحديث لمصفوفة ISA: 8 ديسمبر 2026.
- مرجع الحالة الحالي: `docs/ISA_BASELINE.md` و`docs/IMPLEMENTATION_STATUS.md`.

## القرار الحالي

1. النواة الأساسية Single-Cycle: التعليمات المدعومة تنجز آثارها المعمارية في دورة واحدة، مع commit عند حافة الساعة المحددة، باستثناء دخول trap كما هو موثق.
2. المصفوفة الحالية 54 تعليمة: 40 RV32I (بما فيها FENCE) + 8 RV32M + 6 Zicsr.
3. MRET خارج عدد 54، لكنه ينفذ للعودة من Machine trap/interrupt.
4. FENCE مدعومة بنقطة ترتيب عامة محافظة، وفق فرضيات النواة الحالية: in-order single-cycle، بلا cache أو store buffer أو outstanding/reordered memory requests.
5. FENCE.I غير مدعومة لأنها من Zifencei وخارج baseline؛ يختبر ترميزها كـillegal instruction.
6. Multi-Cycle للدراسة والمقارنة فقط؛ الأرشيف الطلابي FSM-19 هو baseline متعدد الدورات القديم.
7. Pipeline تحسين اختياري بعد استقرار baseline واجتياز بوابات القبول وموافقة الفريق.
8. اللوحة/FPGA/pinout ليست جزءاً من قرار صحة ISA. FPGA prototype DE10-Lite والحساس المادي اختياريان حسب استمارة التخرج.
9. SystemVerilog هي لغة RTL المرجعية للنسخة الأساسية. VHDL من المراجع التعليمية لا يدمج بلا قرار مستقل.

## الأسباب

- فصل صحة ISA/RTL عن تفاصيل منصة غير محددة.
- تطوير واختبار النواة بوحدات memory models واضحة.
- عدم إضافة pipeline أو تغيير single-cycle contract دون دراسة أثر واختبارات.
- أضيفت FENCE بعد تدقيق المتطلبات التي تتطلب RV32I الأساسي؛ كانت المصفوفة السابقة 53 (39 RV32I + 8 RV32M + 6 Zicsr) وهي لقطة تاريخية لا الحالة الحالية.

## العواقب

- IMEM read وDMEM read combinational في عقد النواة الحالي، وwrites edge-triggered.
- DIV/REM combinational بالكامل؛ iterative divider لا يحقق Single-Cycle.
- لا تستخدم FSM متعدد الدورات أو start/busy/done على مستوى تنفيذ التعليمة.
- يجب تحديد CSR/trap policy والمقاطعات بدقة.
- لا يمكن إعلان Fmax أو Quartus fit أو hardware success قبل اختيار FPGA وتشغيل الأدوات الفعلية.
- FENCE يجب إعادة تقييمها عند إدخال cache أو store buffer أو posted writes أو outstanding/reordered operations.
- لا يصح استخدام نجاح Yosys generic structure على أنه نجاح Intel Quartus Fitter.

## ما يبقى غير محسوم

- معنى ومواصفات PC control interface كما تقصدها الاستمارة، ويجب تأكيدها مع المشرف.
- CPU-driven UART MMIO وUART ISR test.
- bare-metal C build بواسطة RISC-V GCC.
- الاختيار النهائي للذاكرة/اللوحة في المسار الاختياري.
- clock/device/pin constraints بعد اختيار board.
- سياسة خدمة متزامنة لمصادر external/I²C/UART interrupt.

## التحقق الحالي

- CI #712: 7/7 PASS على SHA `285795d3a08d552b491615224ece41e24faffa61`.
- Icarus سجل PASS FENCE، PASS UART MMIO unit، وPASS CPU/MMIO/I²C Sensor BFM integration.
- لا ندعي RISC-V ACT certification أو full-core formal proof.
- PR #17 لا يزال Draft وغير مدمج في `main`.

## إعادة فتح القرار

لا يتغير قرار Single-Cycle أو نطاق ISA إلا بموافقة صريحة بعد تحليل أثر على microarchitecture والذاكرة والمقاطعات والاختبارات والجدول الزمني.