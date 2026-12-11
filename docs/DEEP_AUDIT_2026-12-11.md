# التدقيق الهندسي الشامل RV32IM — 11 ديسمبر 2026

## مرجعية التدقيق
- الفرع: hardening/trap-illegal-mei-priority-20261211
- الرأس الذي اجتاز CI: 44e3cbd0af9bbe40a9809b1f221884fcf65e176a
- CI #878: 9/9 وظائف ناجحة؛ التشغيل 48744339468.
- حزمة Quartus/Questa: Artifact 16500669059، SHA-256 للأرشيف الداخلي 43884a81c896da6c55e7d4f2082a1e040ab42b47b9b72d33a724d1e168489270.
- main بقي عند 3ebd421cc42d95a366114b762c5703d357612b34.
- PR #17 بقي Draft/Open/Not merged وقاعدته feature/mmio-i2c-controller.

هذا التدقيق خاص بمشروع RV32IM بعرض 32 بت، ولا يخلطه بمشروع CPU16 المنفصل. مصفوفة ISA المعتمدة 54 مدخلاً: 40 RV32I بما فيها FENCE، و8 RV32M، و6 Zicsr. MRET خارج العد وFENCE.I خارج النطاق.

## الخلاصة
تمت مراجعة RTL الأساسية وtop-level وUART وI2C وBooth وtestbenches وFirmware C/Assembly وPC-control client/protocol وسكربتات البناء والتحقق ومصفوفات ISA والتحقق ومشاريع Quartus وقيود DE10-Lite وسكربتات Questa وسجلات CI #876 و#878. لم يظهر عيب RTL وظيفي جديد مثبت يستدعي تعديلاً تخمينياً للنواة أو I2C أو Booth.

## العيوب المؤكدة والإصلاحات
1. سباق أخذ عينة UART IRQ في testbench: أضيف تأخير عينة 1 ns بعد RX_VALID لتفادي sampling قبل استقرار continuous IRQ في Icarus. لا تغيير RTL لهذا الإصلاح. CI #876 و#878 أثبتا نجاح UART في Icarus وVerilator.
2. اختلاف نسخ RTL/testbench في المكتبة العربية: تمت مزامنة خمس نسخ، وأضيف byte-for-byte guard. CI #878 أكد تطابق النسخ الخمس.
3. مهلة SerialClient: أصبحت deadline واحدة تشمل write/read مع استعادة timeout settings في finally، ورفض timeout غير الموجبة وغير المحدودة، ومنع busy-spin. CI #878 اجتاز 17/17 اختبار Host/Protocol بما فيها blocking read/write.
4. نقص تقرير التدقيق في حزمة ZIP: فحص artifact CI #878 كشف أن README المكتبة يشير إلى docs/DEEP_AUDIT_2026-12-11.md لكن package builder لم يكن يدرجه. أضيف الملف إلى قائمة package builder واختبار regression يفرض وجوده. يجب أن تجتاز هذه المعالجة CI التالي قبل اعتماد حزمة إصدار جديدة.

## مراجعة الوحدات
- Core RV32IM/Zicsr: decode والتحكم وALU والفروع والقفز وload/store وbyte lanes والمحاذاة وCSR write-intent/read-only والعدادات وtrap entry وMRET وأولوية synchronous exception على MEI. تغطي الاختبارات illegal instruction وECALL وEBREAK وCSR/fetch/load/store faults والمحاذاة وMRET. سياسة misa=0 لا توفر وحدها آلية platform capability discovery؛ هذا القبول لا يزال مفتوحاً.
- RV32M/Booth: 401,024 مقارنة signedness لوحدة Booth و100,000 حالة full-core عبر العمليات الثماني، مع Yosys وformal CSA invariant محدود. هذا ليس formal proof كاملاً.
- I2C: START وRepeated START وSTOP و7-bit address وREAD/WRITE وACK/NACK وclock stretching وtimeout/recovery وIRQ/W1C وreset وseeded writes وspike filter. لا إثبات multi-master arbitration أو حساس فعلي.
- UART: 8N1 وLSB-first وread-clear وoverrun/framing recovery وglitch rejection وbusy TX وBAUD_DIV وIRQ/W1C وback-to-back RX وreset mid-frame. GCC C Machine ISR لحالات RX/TX_DONE/errors اجتاز.
- Top-level: MMIO decode وbyte strobes وfault path وتجميع ext_irq/i2c_irq/uart_irq ومسارات reset وIMEM/DMEM. المقاطعة level-sensitive؛ لا إثبات التقاط النبضات القصيرة أو event FIFO.
- PC-control: CI #878 أثبت PING/INFO ورفض CRC/length/command غير الصحيح وREAD_REG/WRITE_REG وNACK/TIMEOUT recovery وtruncated-frame resynchronization وCRC-checked replies باستخدام Sensor BFM. لا إثبات USB-UART أو sensor مادي.

## نتائج CI #878
Icarus وVerilator وYosys وFormal CSA invariant وDII/Sail وFPGA demo وDE10-Lite wrapper نجحت. Icarus نفّذ core/CSR/trap/RV32I/RV32M/FENCE/UART/I2C/CPU integration/GCC C/PC-control end-to-end. Host tests 17/17. Package release نجح لكن كشف نقص ملف التدقيق المذكور أعلاه، ويجري إصلاحه في المصدر.

## مصفوفة التحقق
123 سجل تحقق غير فارغ. الصفان 119 و120 PASS على CI #876. الصف 106 PC-HOST-CONTROL والصفوف 113 و121 و122 PASS على CI #878. صفوف Quartus synthesis/Fitter/TimeQuest لم تصبح PASS.

## حدود الإثبات المفتوحة
- Questa vlog/vsim الفعلي لم يثبت تشغيله؛ الموجود static DO-script validation.
- Quartus Analysis & Synthesis/Fitter/TimeQuest لم يثبت تشغيله على هدف DE10-Lite؛ لا SOF معتمد.
- هدف DE10-Lite محدد إلى MAX 10 10M50DAF484C7G مع 17 pin assignments وSDC 50 MHz، لكن timing/resource mapping غير محسوم.
- SDC لا يخترع output-delay لواجهات UART/I2C؛ يجب مراجعة unconstrained I/O بعد تحديد العتاد الخارجي.
- لا FPGA أو sensor أو USB-UART physical bring-up.
- لا RISC-V ACT ولا formal proof كامل للنواة.
- external IRQ level-sensitive؛ short-pulse capture غير مثبت.
- misa=0 مع platform capability discovery مفتوح.
- single-cycle contract لا يملك اختباراً آلياً مستقلاً شاملاً لغياب FSM/wait states.
- async memory compatibility مع block RAM تظل OPEN BLOCKER حتى إثبات mapping/latency على الجهاز.

## الخطوة التالية
بعد نجاح CI على إصلاح package builder، اعتمد artifact الجديد exact-head. ثم شغّل Questa فعلياً وQuartus Analysis & Synthesis/Fitter/TimeQuest على الكمبيوتر، وراجع logs/WLF وتقارير timing/utilization وunconstrained paths. لا يعتمد إغلاق FPGA قبل حسم async memory والقيود الخارجية.
