> **تحديث لاحق / مرجع الحالة:** هذا التقرير الهندسي أُنشئ قبل اكتمال إضافة FENCE ووحدة UART والتكامل top-level. الأرقام والنتائج الواردة فيه (مثل ISA 53 وCI #671) هي لقطات تاريخية على SHA المذكور داخل التقرير ولا تصف الوضع الحالي. الحالة المعتمدة الآن: 54 مدخلاً (40 RV32I incl. FENCE + 8 RV32M + 6 Zicsr)، UART unit PASS، I²C CPU integration PASS، CI #712 7/7 على `285795d3a08d552b491615224ece41e24faffa61`. راجع `IMPLEMENTATION_STATUS.md` و`ISA_BASELINE.md` و`PROJECT_HANDOFF_2026-12-08.md`.

# تقرير التدقيق الهندسي المرحلي — مشروع RISC-V
**التاريخ:** 8 ديسمبر 2026  
**المستودع:** https://github.com/alguniedabdalluh-debug/-RISCV  
**فرع التحقق الأحدث:** `feature/mmio-i2c-controller`  
**الرأس الذي اجتاز CI #671:** `4cad0633ea20a1fdc9f2eab4bcb1e8b1174295c7`  
**رابط CI:** https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47953609231  
**آخر تغيير RTL:** `7bba5171672f4875fdb07d5ea5f517ccdcbff67a`، CI #626، نجاح 7/7.

> **تصحيح مهم:** كانت النسخة السابقة من تقرير التدقيق تصف I2C/MMIO بأنها غير منفذة. هذا الوصف أصبح تاريخيًا وغير صحيح بعد فرع `feature/mmio-i2c-controller`: يحتوي هذا الفرع الآن على RTL لمتحكم I2C وسجلات MMIO وwrapper للتكامل واختبارات مستقلة وتكامل CPU مع نموذج حساس. لكنها لا تزال غير مدمجة في `main`، ولم تُختبر على FPGA أو حساس مادي.

## 1. الحكم التنفيذي
المشروع يملك الآن نواة RV32 أحادية الدورة، ومضاعف Booth، ودعم Machine traps/CSR ومقاطعة خارجية، وإضافة I2C/MMIO مدمجة في مسار العرض الرقمي على فرع التطوير. النتيجة الأقوى هي نجاح سلسلة محاكاة رقمية من برنامج CPU حتى ناقل I2C ونموذج حساس ثم رجوع القيمة للمعالج وخدمة IRQ عبر ISR/W1C/MRET.

الحالة: **تحقق RTL/Simulation متقدم، لا اكتمال عتادي ولا شهادة امتثال ISA كاملة.**

## 2. هوية النسخة والفروع
- فرع التطوير: `feature/mmio-i2c-controller`.
- الرأس الحالي المفحوص: `4cad0633ea20a1fdc9f2eab4bcb1e8b1174295c7`.
- CI #671: 7/7 PASS على الرأس نفسه.
- آخر تعديل فعلي على RTL: `7bba5171672f4875fdb07d5ea5f517ccdcbff67a`، CI #626 (7/7). التعديلات بعده وثائق وسجلات وملفات artifacts.
- `main` بقي عند الرأس `3ebd421cc42d95a366114b762c5703d357612b34` وقت الفحص، ولا يتضمن إضافة I2C.
- لا تدمج PR أو تنقل RTL إلى main تلقائيًا؛ هذه المراجعة توثق وتطلب مراجعة منفصلة.

## 3. النطاق المعماري
- datapath بعرض 32-bit، ونواة Single-Cycle مكتوبة SystemVerilog.
- 53 تعليمة في المصفوفة: 39 من RV32I المختارة، 8 من RV32M، و6 من Zicsr.
- FENCE مستبعدة؛ MRET موجودة كتعليمة تحكم Machine إضافية خارج عدد 53.
- لا يصح وصف ذلك بأنه تنفيذ كامل لـRV32IM أو شهادة RISC-V compliance.
- ملف core الرئيسي لم يتغير منذ دمج مسار I2C؛ wrapper الطرفية يحافظ على واجهة data port التوافقية دون wait-state/ready-valid.

## 4. I2C وMMIO
الملفات:
- `rtl/i2c_master_mmio.sv`: متحكم I2C، سجلات MMIO وآلة حالات FSM.
- `rtl/rv32_mmio_i2c_demo_top.sv`: يربط core وذاكرة demonstration وفك عناوين MMIO ومصدر IRQ.
- `tb/tb_i2c_master_mmio.sv`: اختبار مستقل للبروتوكول.
- `tb/tb_rv32_mmio_i2c_demo_top.sv`: اختبار تكامل البرنامج والمعالج والحساس الافتراضي.
- `firmware/i2c_mmio_demo.hex`: صورة firmware من 66 تعليمة.
- `scripts/make_i2c_mmio_demo.py`: مولّد لهذه الصورة المحددة، وليس assembler عامًا.
- `docs/I2C_MMIO_INTERFACE.md`: خريطة السجلات والتوقيت والحدود.

خريطة السجلات عند `0x40000000`: CTRL +0x00، STATUS +0x04، TXDATA +0x08، RXDATA +0x0C، CLKDIV +0x10، TARGET +0x14، CMD +0x18، IRQ_EN +0x1C، IRQ_STATUS +0x20.

النطاق هو Single-Controller، 7-bit addressing، nominal Standard-mode 100 kHz. الأوامر تشمل START/repeated START/STOP/WRITE/READ وإرسال TARGET مع R/W. المخرجات open-drain بمعنى drive-low أو high-impedance؛ لا يقود RTL مستوى HIGH.

## 5. دليل المحاكاة والتكامل
CI #671 نفذ سبع وظائف ونجحت كلها:
1. Icarus Verilog simulation.
2. Strict Verilator lint، بما في ذلك وحدة I2C وtop التكامل.
3. Yosys structural check.
4. FPGA demo system simulation.
5. Formal Booth CSA invariant.
6. Direct DUT/Sail RVFI-DII tandem.
7. Sail RVFI-DII reference replay.

تفاصيل regressions من سجلات Icarus:
- full-core RV32I ALU: 190,000 checks.
- full-core RV32M: 100,000 checks (12,500 زوجًا × 8 عمليات).
- Booth radix-4: 401,024 signedness comparisons.
- decoder X-safety fuzz: 10,000 كلمات تعليمة عشوائية.
- I2C standalone: START/repeated START/STOP، 7-bit address W/R، ACK/NACK، clock stretching، timeout، sticky status/W1C، masks/byte strobes، حماية الإعداد أثناء bus active، منع الكتابة أثناء BUSY، 16 بايتًا شبه عشوائية ببذرة `C0FFEE17`، وreset أثناء نقل بايت.
- firmware generator أنتج 66 تعليمة، وCI تأكد أن ملف HEX مطابق للمولّد.
- تكامل end-to-end: البرنامج يهيئ I2C، يقرأ سجل الحساس الافتراضي `0x02` من العنوان `0x50`، ويعيد `0x5A` إلى سجل المعالج `x5`. اختبار التكامل يتحقق من مقاطعة Machine External cause `0x8000000B`، ومسح DONE بعملية W1C، ثم MRET دون trap ثانٍ غير متوقع.
- CI #671 library guard: 11 ملفًا مطلوبًا، 53 صف تعليمة، 102 صف تحقق، نسخ CSV متزامنة وروابط README داخلية صحيحة.

التحقق المرجعي DII/Sail محدود ومحدد بالمسارات المولدة. Formal يثبت خاصية حفظ مجموع CSA فقط، وليس صحة Booth الكاملة أو تكافؤ النواة كلها.

## 6. تحليل artifacts مستقلاً
- حزمة CI #671: CRC/ZIP test ناجح، 39 عنصرًا، 424,411 بايتًا مفكوكًا. مصفوفتا التعليمات والتحقق موجودتان؛ أظهر الحارس 53 تعليمة و102 صف تحقق.
- أُعيد تشغيل سكربتي الحراسة محليًا على snapshot CI #671؛ كلاهما PASS.
- لا توجد في بيئة التدقيق المحلية أدوات `iverilog`, `vvp`, `verilator`, `yosys`, `ghdl` أو `quartus_sh`. لذلك لا أنسب محاكاة RTL المحلية إلى هذا الفحص؛ محاكاة RTL مثبتة من سجلات CI الرسمية، بينما الفحوص المحلية هنا هي حارسات Python وفحص ZIP/VCD وقراءة تقارير الأدوات.
- تحليل VCD تكامل CPU/I2C أظهر وسيط SCL منخفض 5.00 µs ومرتفع 5.04 µs، بما يعادل نحو 99.6 kHz رقميًا في نموذج المحاكاة. هذا ليس قياسًا كهربائيًا من لوحة فعلية.
- Yosys لوحدة I2C منفردة: 265 خلية في structural check، و1,368 generic cells بعد synth، و0 structural problems، ولا latches مستنتجة. هذه ليست ALM/LAB أو device utilization.
- تقارير Yosys للنظام الكامل تتطلب مراجعة موارد/ذاكرة وتوقيت الجهاز الفعلي.

## 7. التحذيرات التي يجب عدم إخفائها
- Icarus يصدر diagnostic بأن constant selects في بعض `always_*` لا تدعمها المحاكاة بدقة sensitivity المحدودة، ويتعامل مع كل البتات؛ التشغيل يمرّ، لكن يمكن تنظيف صياغة الكتل لتقليل الرسائل.
- تكامل firmware يصدر `$readmemh` warning لأن صورة HEX فيها 66 كلمة، بينما ROM مهيأة إلى 128 كلمة. بقية الكلمات مبدئيًا NOP والاختبار يمرّ، لكن ينبغي جعل عدد القراءة صريحًا أو تمرير parameter مناسب مع الحفاظ على سلوك NOP.
- تحذيرات Icarus غير قاتلة ولا تعني أن كل أدوات HDL خالية من diagnostics.

## 8. حدود التصميم المفتوحة
- لا multi-controller arbitration/synchronization، ولا 10-bit addressing، ولا slave mode، ولا FIFO/DMA، ولا SMBus PEC أو bus-clear recovery.
- timeout يحرر مخارج المتحكم لكنه لا يضمن إزالة خط stuck/short فعلي.
- `tri1` في testbench pull-up رقمي مثالي؛ لا يحاكي مقاومة/سعة الخط أو rise-time أو voltage thresholds.
- لا board-level bidirectional open-drain pad wrapper أو pin assignments أو I/O standards أو clock constraints.
- لم يحدد FPGA board/device؛ لا Quartus Analysis & Synthesis أو Fitter أو TimeQuest، ولا Fmax/slack، ولا .sof ولا برمجة لوحة.
- واجهة ذاكرة core ذات قراءة توافقية قد لا تلائم embedded block RAM متزامنة القراءة على بعض الأجهزة.
- المضاعف والقاسم combinational وقد يهيمنان على critical path.
- لا full-core formal proof، ولا full Booth equivalence, ولا RISC-V ACT certification ولا upstream TestRIG vengine.

## 9. خطة الإغلاق ذات الأولوية
1. فتح PR رسمي لسلسلة I2C/التدقيق بعد مراجعة اعتماد الفرع، وعدم الدمج قبل مراجعة diffs/CI.
2. تنظيف التحذيرات غير القاتلة وكتابة assertions للحدود.
3. توسعة I2C robustness: stuck-line recovery، error scenarios، clock-stretch boundaries، and randomized transaction sequencing.
4. تحديد board/device وحساس وجهد I/O وpull-ups وقيم RC بناءً على متطلبات فعلية.
5. تكييف الذاكرة (latency-aware design أو logic memories) والتوليف باستخدام Quartus.
6. تنفيذ Fitter/TimeQuest ومراجعة resource/timing، ثم SOF والاختبار المادي مع waveform/logic analyzer.

## 10. روابط المصدر
- [RTL I2C controller](../rtl/i2c_master_mmio.sv)
- [CPU/MMIO integration top](../rtl/rv32_mmio_i2c_demo_top.sv)
- [Standalone I2C testbench](../tb/tb_i2c_master_mmio.sv)
- [CPU/I2C integration testbench](../tb/tb_rv32_mmio_i2c_demo_top.sv)
- [I2C register and timing spec](I2C_MMIO_INTERFACE.md)
- [Latest CI #671](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47953609231)
- [Master handoff](PROJECT_HANDOFF_2026-12-08.md)
