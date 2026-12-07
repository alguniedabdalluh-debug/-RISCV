# 05 — مخاطر FPGA وخطة الإكمال الفيزيائي

## 1. العائق الرئيسي: ذاكرة بقراءة غير متزامنة

النواة الحالية تحتاج إلى:
- Instruction ROM read combinational.
- Data RAM read combinational.
- Data writes synchronous مع أربع byte strobes.

في عائلة Intel MAX 10 M9K:
- كتل M9K تدعم fully synchronous SRAM.
- لا تدعم asynchronous/unregistered memory inputs.

والقيد نفسه موجود في Cyclone IV M9K؛ دليل Cyclone IV يذكر أن M9K لا تدعم asynchronous (unregistered) memory inputs. لذلك يشمل التعارض كلًا من DE10-Lite (MAX 10) وDE0-Nano (Cyclone IV)، ولا يُحل بمجرد اختيار DE0-Nano بدل DE10-Lite.

المراجع الرسمية/الفنية:
- [Intel MAX 10 Embedded Memory Operation Modes](https://docs.altera.com/r/docs/683431/current/max-10-embedded-memory-user-guide/intel-max-10-embedded-memory-operation-modes?contentId=xqYpBW5UP4pS496i79iq0Q).
- [Intel Cyclone IV Device Handbook — Chapter 3](https://www.intel.com/content/www/us/en/content-details/654744/cyclone-iv-device-handbook-volume-1-chapter-3-memory-blocks.html).

المعنى: لا يمكن افتراض أن RAM ذات 16K × 32-bit (512 Kib) ستتحول إلى M9K مع المحافظة على single-cycle read behavior. قد تنتهي بعض الذاكرة إلى logic/registers أو تحتاج إعادة تصميم. لم يجر Quartus fit بعد، ولذلك لا يوجد قياس موارد أو Fmax.

المصفوفتان الحالية تحتويان 524,288 bit في data RAM و8,192 bit في instruction ROM؛ الإجمالي 532,480 bit (520 Kib) قبل أي موارد إضافية. رقم 594 Kbit المعلن لـDE0-Nano أكبر من مجموع البتات الخام، لكنه لا يثبت fit لأن M9K لا تقبل asynchronous read inputs، كما أن توزيع الكتل والـbyte enables والـports والتوقيت يحتاج Quartus.

## 2. الخيارات المعمارية المفتوحة

### الخيار A — تقليل RAM الفيزيائية

- إبقاء core contract كما هو.
- اختيار حجم RAM صغير بعد تجربة Quartus.
- إبقاء محاكاة DII 64 KiB إذا احتجنا تغطية واسعة، مع توثيق اختلاف سعة ذاكرة العرض الفيزيائية عن نموذج المحاكاة.
- المخاطر: الحد من حجم firmware/data الذي يمكن تشغيله فعليًا.

### الخيار B — ذاكرة خارجية asynchronous SRAM

- إبقاء single-cycle read contract إذا كانت ذاكرة SRAM الخارجية متاحة ومناسبة.
- يحتاج controller/pin mapping/voltage/timing.
- لا تفترض أن لوحة SDRAM توفر SRAM غير متزامنة؛ SDRAM synchronous وتحتاج controller وlatency handling.

### الخيار C — تغيير عقد الذاكرة

- تحويل واجهة الذاكرة إلى synchronous أو latency-aware.
- يتطلب multi-cycle memory stage أو ready/wait أو pipeline/handshake.
- هذا يغير قرار single-cycle ويحتاج موافقة صريحة ومراجعة الاختبارات كاملة.

لا يتم اختيار أي من هذه الخيارات ضمنيًا في هذه المكتبة.

## 3. اللوحات والميزانية

سقف الميزانية 140 USD شامل الشحن إلى اليمن.

- DE10-Lite: صفحة Terasic تذكر MAX 10 10M50 و50K logic elements و1,638 Kbit M9K و64 MB SDRAM وسعرًا أساسيًا معلنًا 140 USD قبل الشحن. هذا وحده يستهلك سقف الميزانية قبل الشحن؛ لذلك لا يمكن اعتباره مناسبًا للميزانية الإجمالية دون خصم/عرض وشحن مؤكد.
- DE0-Nano: صفحة Terasic تذكر Cyclone IV EP4CE22 و22,320 logic elements و594 Kbit embedded memory و32 MB SDRAM وسعرًا أساسيًا معلنًا 108 USD (87 USD أكاديميًا) قبل الشحن. **قائمة الطلب الحالية تعرض اللوحة غير متوفرة** لكل من standard وacademic kits، مع تاريخ توفر متوقع 15 يناير 2027. هذا تاريخ معلن من البائع وليس ضمانًا للتوريد أو الشحن إلى اليمن. راجع [صفحة المواصفات](https://www.terasic.com.tw/cgi-bin/page/archive.pl?Language=English&No=593&PartNo=2) و[حالة المخزون والطلب](https://www.terasic.com.tw/cgi-bin/page/archive.pl?CategoryNo=139&Language=English&No=593I&PartNo=7).
- لا تُعتمد أي لوحة قبل إثبات السعر النهائي شامل الشحن والضرائب المحتملة، وتأكيد التوفر والشحن إلى اليمن.

روابط المنتجين:
- [Terasic DE10-Lite](https://www.terasic.com.tw/cgi-bin/page/archive.pl?Language=English&No=1021&PartNo=2%2F1000)
- [Terasic DE0-Nano](https://www.terasic.com.tw/cgi-bin/page/archive.pl?Language=English&No=593&PartNo=2)

## 4. بوابات الإكمال قبل اعتبار FPGA جاهزًا

- [ ] اختيار exact board + FPGA part ضمن الميزانية النهائية مع إثبات الشحن.
- [ ] قرار موثق لحجم RAM الفيزيائية وlatency contract.
- [ ] تعيين clock frequency من دليل اللوحة.
- [ ] تعيين pins وI/O standards وreset polarity وLED/IRQ wiring.
- [ ] Quartus Analysis & Elaboration.
- [ ] Quartus Analysis & Synthesis مع تقرير memory inference.
- [ ] Quartus Fitter بلا fit errors وتوثيق utilization.
- [ ] TimeQuest constraints وsetup/hold timing report وcritical path وFmax.
- [ ] معالجة warnings ذات أثر وظيفي/توقيت.
- [ ] توليد .sof أو ملف البرمجة المناسب.
- [ ] برمجة فعلية للوحة.
- [ ] اختبار reset، firmware، x0، ALU، load/store/lanes، traps، LEDs وinterrupt.
- [ ] حفظ logs وreports والـSHA/نسخة QSF المستخدمة.

## 5. العناصر المفتوحة رسميًا

- [ADR-002](../docs/ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md) — قرار عقد الذاكرة.
- [Issue #13](https://github.com/alguniedabdalluh-debug/-RISCV/issues/13) — معالجة توافق asynchronous memory مع FPGA.
- لا توجد نتيجة Quartus synthesis أو Fitter أو TimeQuest.
- لا توجد .sof.
- لم تُبرمج لوحة فعلية.

## 6. بوابة قبول التسليم الجامعي

قبل العرض النهائي يجب إعداد:
1. وصف ISA/architecture ونطاق الـ53 بدقة.
2. RTL source وشرح كل وحدة.
3. Testbench suite ونتائج CI على SHA محدد.
4. waveform لبعض الحالات الحرجة مع تفسير.
5. تقرير Yosys وVerilator.
6. تقرير Quartus/Fitter/TimeQuest عند اختيار الجهاز.
7. صور/فيديو تشغيل فعلي على اللوحة إذا كانت ضمن متطلبات الكلية.
8. limitations واضحة: لا ACT، لا full-core formal، ولا ادعاء ISA compliance كامل.


## 7. قرار مرحلي منفذ ومتحقق بمحاكاة CI

راجع [ADR-003](../../docs/ADR-003_COMPACT_ASYNC_LOGIC_MEMORIES.md): أصبحت ذاكرة FPGA demo الافتراضية 64 × 32-bit ROM و64 × 32-bit RAM، مع `romstyle="logic"` و`ramstyle="logic"`، مع بقاء core Single-Cycle وذاكرة DII ذات 64 KiB مستقلة. اجتاز هذا التغيير CI #568 بنتيجة 7/7 على SHA `3a97bb1f9a8ffc3bb017487dde41c930c82a4565`. لا تزال Quartus/Fitter/TimeQuest والملاءمة الفيزيائية غير متحققة.