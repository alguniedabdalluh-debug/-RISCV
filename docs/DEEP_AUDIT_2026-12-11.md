# التدقيق الهندسي الشامل RV32IM — 11 ديسمبر 2026

## نطاق المراجعة
المستودع: alguniedabdalluh-debug/-RISCV
فرع العمل: hardening/trap-illegal-mei-priority-20261211
رأس التعديلات: 1fd346bddd62a7ff02ebc93db3e745d23843421d
آخر CI مكتمل: #876، تسع وظائف ناجحة من تسع على SHA 31a9644c49ca0c24abbd63ba56a93abfb44eae26.

هذا التدقيق يخص RV32IM بعرض 32 بت فقط. مصفوفة ISA المعتمدة ما زالت 54 مدخلاً: 40 RV32I بما فيها FENCE، و8 RV32M، و6 Zicsr. MRET مسار privileged إضافي خارج العد، وFENCE.I خارج النطاق. لا يخلط هذا العمل بمشروع CPU16 المنفصل.

## الخلاصة التنفيذية
راجعت ملفات RTL الأساسية، top-level، UART وI2C وBooth، testbenches الرئيسة، firmware C، PC-control client/protocol، سكربتات البناء والتحقق، مصفوفات ISA والاختبارات، مشاريع Quartus وقيود DE10-Lite وسكربتات Questa، إضافة إلى سجلات وأرشيف CI #876. لم يظهر في هذه الجولة عيب RTL وظيفي جديد مثبت يستدعي تغييرات تخمينية في النواة أو I2C أو Booth. ثبتت ثلاثة عيوب في testbench وتسليم المكتبة وطبقة PC-client، وعولجت.

## العيوب المؤكدة والإصلاحات

### 1. سباق أخذ عينة UART IRQ بين المحاكيات — أُصلح واختُبر
فشل CI #875 في tb/tb_uart_mmio.sv عند فحص IRQ فور انتظار rx_valid. أظهر VCD أن rx_valid وirq ارتفعتا عند timestamp 24595000. السبب أن testbench استأنف بعد تحديث NBA وقبل استقرار continuous assignment في Icarus. أضيف تأخير عينة 1 ns بعد كل انتظار RX_VALID. لم يتغير RTL. CI #876 نجح 9/9، واختبار UART اجتاز Icarus وVerilator.

### 2. اختلاف نسخ RTL/testbench داخل المكتبة العربية — أُصلح محلياً وعلى الفرع، CI ينتظر
كانت نسخ 03_RTL_والتنفيذ متقادمة ولا تطابق المصدر الجذري في UART MMIO وtop التكامل وtestbench التكامل وtestbench UART؛ كما كانت نسخة BFM المنفصلة غائبة. تمت مزامنة خمسة ملفات: rv32_mmio_i2c_demo_top.sv وuart_mmio.sv وi2c_sensor_register_bfm.sv وtb_rv32_mmio_i2c_demo_top.sv وtb_uart_mmio.sv. أضيف فحص byte-for-byte إلى scripts/check_risc_library.py. اختبار محلي أكد تطابق النسخ الخمس. هذه الإضافة تنتظر CI على الرأس 1fd346b.

### 3. مهلة SerialClient لا تشمل عمليات serial.read/write الحاجبة — أُصلح واختُبر محلياً، CI ينتظر
كانت المهلة تبدأ بعد serial.write ولا تضع حدوداً فعلية على serial.read؛ لذلك يمكن أن يحجب pySerial إلى ما لا نهاية عند timeout=None. إعداد CLI كان يحد المشكلة لكنه لا يحمي مستخدم المكتبة مباشرة. أصبح deadline يبدأ قبل الكتابة، وتضبط مؤقتاً read timeout وwrite timeout بما لا يتجاوز الزمن المتبقي، ثم تستعاد إعدادات المنفذ الأصلية داخل finally. رُفضت timeout غير الموجبة أو غير المحدودة، وأضيف تأخير قصير عند القراءة non-blocking الفارغة لمنع busy-spin. أضيفت اختبارات حجب القراءة والكتابة واختبار 0 والسالب وinf وNaN. النتيجة المحلية 17/17 PASS، وCI على الرأس الحالي مطلوب.

## مراجعة التصميم حسب الوحدة

### RV32IM/Zicsr core
راجعت decode والتحكم، ALU والفروع والقفز، load/store وbyte lanes والمحاذاة، CSR write-intent/read-only، machine counters، trap entry وMRET، وأولوية synchronous exception على MEI. تغطي الاختبارات illegal instruction وECALL وEBREAK وCSR access faults وfetch/load/store faults والمحاذاة وMRET. لا يوجد عيب RTL جديد مثبت في هذه الجولة. سياسة misa=0 قرار محدود يجب وصفه بوضوح؛ لا تعتبر اكتشافاً ديناميكياً كاملاً للخصائص.

### RV32M / Booth
أدلة CI تتضمن 401024 مقارنة signedness لوحدة Booth و100000 حالة full-core عبر العمليات الثماني RV32M، إضافة إلى Yosys وformal invariant محدود لحفظ مجموع CSA. هذا البرهان لا يثبت كامل المضاعف أو النواة.

### I2C MMIO
اختبارات I2C تغطي START وRepeated START وSTOP و7-bit addressing وREAD/WRITE وACK/NACK وclock stretching وtimeout وrecovery وIRQ/W1C وreset أثناء المعاملة وseeded writes. يوجد filter regression لنبضات قصيرة في إعداد CI المحدد. لا تدّعي هذه الأدلة multi-master arbitration أو اختبار حساس حقيقي.

### UART MMIO
CI #876 اجتاز 8N1 وLSB-first وDATA read-clear وoverrun retention وframing recovery وglitch rejection وbusy TX وBAUD_DIV وIRQ/W1C والإطارات المتتالية وإعادة الضبط وسط RX/TX. كما اجتاز GCC C Machine ISR لحالات RX وTX_DONE والأخطاء.

### Top-level وذاكرة
راجعت decode لـMMIO وbyte strobes وfault path وتجميع ext_irq وi2c_irq وuart_irq ومسارات reset وIMEM/DMEM. إشارة المقاطعة المجمعة level-sensitive؛ لا يوجد إثبات التقاط نبضات خارجية قصيرة أو event FIFO. قراءة الذاكرة asynchronous قد تمنع استنتاج block RAM synchronous دون تغيير latency؛ لا يمكن حسم utilization أو Fmax قبل Quartus الحقيقي.

### PC-control وFirmware C
CI #876 يثبت المسار الرقمي PC-control frame إلى UART MMIO ثم CPU firmware ثم I2C BFM ثم استجابة UART، إضافة إلى بناء GCC bare-metal وELF/image checks. هذا لا يثبت كابل USB-UART فعلياً أو مستشعراً أو لوحة مبرمجة.

## الاختبارات المحلية المتاحة
- Python host/client tests: 17/17 PASS على النسخة المعدلة محلياً.
- package builder tests: 2/2 PASS.
- check_risc_library.py: PASS، 13 ملفاً مطلوباً، 54 ISA، و121 صف تحقق في حزمة المصدر الأساسية وقت الفحص، CSV synchronized، وخمس نسخ RTL/test byte-synchronized.
- check_instruction_matrix.py: PASS، 54 مدخلاً فريداً.
- check_pc_control_image.py: PASS، ELF32 RISC-V، entry 0x80000000، IMEM 512 وDMEM 64.
- check_quartus_project.py: PASS static preflight لمشروعي Quartus وDE10-Lite، بما فيها device و17 pin assignments وI/O standards وSDC ومصادر RTL والfirmware.
- check_questa_scripts.py: PASS static validation لستة DO files واعتماديات RTL/testbench/firmware.
- py_compile لملفات host/tests/scripts: PASS.
هذه نتائج Python وstatic validation. لا تتوفر في runtime الحالي برامج Icarus أو Verilator أو Yosys أو Questa أو Quartus لتشغيل محاكاة HDL محلياً؛ أدلة HDL المعتمدة هي CI #876.

## مصفوفة الاختبار
المصفوفة تتحدث إلى 123 صف تحقق غير فارغ. الصفان 119 و120 أصبحا PASS استناداً إلى CI #876 على SHA 31a9644. الصف 113 واختبارا 121 و122 ينتظرون CI على الرأس 1fd346b: 17 اختبار عميل، bounded SerialClient deadline، وتطابق نسخ RTL/testbench الخمس.

## الحدود غير المثبتة
- لم يتم تشغيل Questa vlog/vsim فعلياً ولم ينتج WLF من Questa.
- لم يتم تشغيل Quartus Analysis & Synthesis أو Fitter أو TimeQuest ولم يصدر SOF من تشغيل فعلي.
- لم تبرمج لوحة DE10-Lite ولم يوصل حساس حقيقي أو USB-UART.
- لا يوجد إثبات ACT أو formal proof كامل للنواة.
- external IRQ level-sensitive ويجب إبقاؤه حتى الخدمة؛ نبضات قصيرة/event FIFO خارج الإثبات الحالي.

## حماية المستودع
main بقي عند 3ebd421cc42d95a366114b762c5703d357612b34. PR #17 بقي Draft/Open/Not merged وقاعدته feature/mmio-i2c-controller.

## الخطوة التالية
يجب نجاح CI على الرأس 1fd346b لإغلاق اختبارات مهلة SerialClient ومزامنة مكتبة التسليم. بعد ذلك تنشأ حزمة إصدار جديدة من نفس SHA. ثم تكون بوابة العمل المحلية تنفيذ Questa وQuartus فعلياً ومراجعة WLF وFitter/TimeQuest؛ اللوحة والحساس الفعليان يظلان مشروطين بتوفر العتاد.
