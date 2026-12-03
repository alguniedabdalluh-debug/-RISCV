# ADR-001 — معمارية Single-Cycle، مجموعة 53 تعليمة، وفصل المنصة

- الحالة: معتمد وفق أحدث توجيه من الطالب.
- التاريخ: 1 ديسمبر 2026.

## القرار
1. النواة الأساسية Single-Cycle: كل واحدة من 53 تعليمة مدعومة تنجز آثارها المعمارية في دورة واحدة، مع commit عند حافة الساعة المحددة.
2. 53 = 39 RV32I selected (باستثناء FENCE) + 8 RV32M + 6 Zicsr.
3. MRET خارج العدد 53 لكنه مطلوب لعودة Machine trap/interrupt إذا ظل دعمها ضمن المتطلبات.
4. Multi-Cycle للدراسة والمقارنة فقط؛ الأرشيف الطلابي FSM-19 هو baseline متعدد الدورات القديم.
5. Pipeline تحسين اختياري فقط بعد اكتمال Single-Cycle واجتياز بوابات القبول وتوفر وقت.
6. لا يتم اختيار لوحة/FPGA أو pinout أو ذاكرة فيزيائية في المرحلة الحالية. التصميم والمحاكاة platform-agnostic.
7. SystemVerilog هي لغة RTL المرجعية للنسخة الأساسية. VHDL من المراجع التعليمية لا يدمج بلا قرار مستقل.

## الأسباب
- آخر توجيه صريح من الطالب.
- فصل صحة الـISA والـRTL عن تفاصيل لوحة لم يتم شراؤها أو تحديدها.
- إمكان تطوير واختبار النواة بوحدات memory models تجريدية ذات read contract واضح.
- تجنب تضخيم النطاق ببدء Pipeline أو peripherals قبل استقرار core.

## العواقب
- يجب أن تكون IMEM read وDMEM read في نموذج core combinational، وwrites edge-triggered. هذا contract محاكاة ووظيفة، وليس إثباتاً أن أي FPGA/board يحقق ذلك.
- يجب تصميم DIV/REM combinational بالكامل؛ iterative divider لا يحقق Single-Cycle.
- لا تستخدم FSM متعدد الدورات أو start/busy/done داخل التعليمة.
- يجب تحديد machine CSR/trap policy بدقة إذا كان interrupt requirement قائماً.
- لا يمكن إعلان Fmax أو final Quartus fit أو hardware success قبل اختيار platform.
- Pipeline له branch/version منفصل بعد قبول baseline.

## ما يبقى غير محسوم
- exact reset vector/reset polarity.
- abstract memory size/address map and out-of-range behavior for simulation.
- misaligned access policy (التوصية: trap).
- supported CSR addresses/fields, mtvec mode, trap priority.
- external IRQ synchronization/ack interface.
- clock and device constraints after board choice.
- whether optional MMIO/UART/I²C is required by project supervisor and how its scope is defined.

## إعادة فتح القرار
لا يتغير القرار إلا بموافقة صريحة من الطالب/المشرف بعد دراسة موثقة للأثر على ISA والاختبارات والجدول الزمني.