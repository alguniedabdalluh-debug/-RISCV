# نقطة توقف هندسية — Quartus Full Compilation على DE10-Lite — 11 ديسمبر 2026

## الغرض
توثيق نتائج ملفات `ggg-22.txt` و`quartus_files_inventory.txt` وتقارير Quartus التي رفعها المستخدم إلى Dropbox، وتحديد نقطة الاستئناف التالية. هذا تحديث توثيقي فقط؛ لم تُعدّل ملفات RTL أو QSF أو SDC ولم يُجرَ أي تشغيل جديد للأدوات من جانب المساعد.

## هوية التشغيل والأدلة
- مجلد العمل الظاهر في السجلات: `D:\\RV32IM_Graduation_Package_CI882`
- مشروع Quartus: `RISCV_DE10_LITE`
- نسخة الأداة المثبتة سابقاً والمستخدمة في هذا المسار: Quartus Prime Standard Lite 25.1std.0 Build 1129.
- الجهاز المستهدف في إعدادات المشروع: MAX 10 `10M50DAF484C7G`.
- Top-level: `rv32_de10_lite_top`.
- ملفات الأدلة في Dropbox: `ggg-22.txt`, `quartus_files_inventory.txt`, `RISCV_DE10_LITE.map.rpt`, `RISCV_DE10_LITE.fit.rpt`, `RISCV_DE10_LITE.sta.rpt`, `RISCV_DE10_LITE.qsf`، مع ملفات المخرجات التي أظهرها الجرد، ومنها `RISCV_DE10_LITE.asm.rpt` و`RISCV_DE10_LITE.sof`.
- مرجع الدليل هو محتوى هذه الملفات كما رفعها المستخدم؛ لم يُعد تشغيل Quartus مستقلاً للتحقق من إعادة الإنتاج.

## الحكم التنفيذي
ظهر في سجل Quartus:
- Analysis & Synthesis: ناجح، 0 errors، 14 warnings.
- Fitter: ناجح، 0 errors، 11 warnings.
- Assembler: ناجح، 0 errors، 0 warnings.
- Timing Analyzer: اكتمل تنفيذ الأداة، 0 errors، 11 warnings، لكنه أعلن صراحة `Timing requirements not met`.
- Full Compilation: `successful`, 0 errors، 36 warnings.

**التمييز الحاسم:** نجاح Full Compilation وFitter وAssembler لا يعني Timing Closure. نتيجة Setup الحالية غير مقبولة عند هدف ساعة 50 MHz، ولا ينبغي اعتبار ملف SOF إثباتاً لصحة التشغيل الفيزيائي أو تحقيق التوقيت.

## موارد FPGA
### Analysis & Synthesis
- Total logic elements: 16,941.
- Total registers: 3,453.
- Total memory bits: 0.

### Fitter
- Logic Elements: 15,234 / 49,760 (31%).
- Registers: 3,453 / 51,509 (7%).
- Pins: 17 / 360 (5%).
- Block memory bits: 0.

هذا يثبت أن الذاكرة لم تُنفّذ كـBlock Memory في هذا التجميع. لا يثبت وحده وجود خلل وظيفي؛ IMEM الحالية مبنية بأسلوب logic ROM/async read، ويجب تقييم بديل BRAM مع أثر latency قبل أي تغيير معماري.

## نتائج التوقيت
الساعة الأساسية `CLOCK_50` هدفها 50 MHz، أي فترة 20 ns.

### Fmax
- Slow 1200mV 85°C: 6.43 MHz.
- Slow 1200mV 0°C: 7.07 MHz.

### Worst-case Setup Slack
- Slow 1200mV 85°C: -135.404 ns، وEnd Point TNS = -163560.556 ns.
- Slow 1200mV 0°C: -121.510 ns، وEnd Point TNS = -144835.842 ns.
- Fast 1200mV 0°C: -45.319 ns، وEnd Point TNS = -44032.678 ns.

### Hold
- Slow 85°C: +0.322 ns.
- Slow 0°C: +0.289 ns.
- Fast 0°C: +0.140 ns.

الـHold موجب في الزوايا المعروضة، لكن ذلك لا يعالج فشل Setup. وجود أربع وحدات `lpm_divide` لـDIV/DIVU/REM/REMU يجعلها مشتبهًا معقولاً في المسار الحرج، لكنه ليس إثباتاً؛ لا تُنسب المشكلة إلى القاسم قبل استخراج تفاصيل أسوأ المسارات.

## قيود SDC ومسارات غير مقيدة
ظهرت قيود `set_false_path` متجاهلة لأن مرشحات السجلات لم تطابق عناصر:
- `ext_irq_meta`
- `rx_meta`
- `sda_meta`
- `scl_meta`

لكل منها رسائل `Ignored filter` و`Ignored set_false_path` في ملف SDC. لا تُعدّل أسماء المرشحات بالتخمين؛ يجب استخراج أسماء نقاط التزامن الفعلية من netlist/TimeQuest أولاً.

Unconstrained Paths Summary:
- Unconstrained Input Ports: 4.
- Unconstrained Input Port Paths: 5.
- Unconstrained Output Ports: 13.
- Unconstrained Output Port Paths: 1078.
- الساعة `MAX10_CLK1_50` مرتبطة بـ`CLOCK_50` وحالتها Constrained.

أسماء المداخل الظاهرة في التقرير تشمل `ARDUINO_IO0`, `ARDUINO_IO14`, `ARDUINO_IO15`, و`SW0`. يجب إعداد input/output delays المناسبة لواجهات اللوحة وفق مصدر/وجهة الإشارات الفعلية، وعدم استخدام false paths كبديل عن قيود I/O.

## التحذيرات التي تستمر من Analysis & Synthesis
1. `ASYNC_REG` غير معروفة كخاصية synthesis في أربعة مواضع ضمن core/I2C/UART/top.
2. إشارات IMEM الداخلية `imem.data_a`, `imem.waddr_a`, `imem.we_a` بلا driver أو initial value في النموذج المستنتج.
3. `mscratch`, `mcause`, `mtval` assigned but never read في هذا top-level المحدد؛ لا تُحذف من RTL العام لمجرد أن هذا التطبيق التجريبي لا يقرأها.
4. تحذير latch للمتغير `i` في reset loop داخل `rv32im_zicsr_singlecycle_core.sv` عند السطر 168؛ هذا التحذير لا يثبت وجود latch في سجل المعالج architectural register file.
5. ثلاث حالات Booth case لا يمكن أن تطابق `booth_code` وفق حدود المجموعة العليا.
6. IMEM غير مستنتجة كـRAM لأن MIF غير مدعوم للعائلة/البنية المختارة حسب رسالة Quartus؛ يلزم تقييم أسلوب ROM inference.
7. أربع وحدات `lpm_divide` ظاهرة ضمن التوليف.
8. Fitter أبلغ عن تعيينات I/O غير مكتملة، وعن ستة pins تحتاج مراجعة متطلبات واجهات 3.3/3.0/2.5V.
9. تحذير LogicLock متعلق بترخيص الميزة، وليس هو سبب فشل Setup.

## تصحيح مقارنة مهم
توجد ملاحظة أقدم في تقرير Paper عن Quartus على Cyclone V `5CGXFC7C7F23C8` وSDC مفقود. ذلك تشغيل/دليل تاريخي منفصل، ولا ينبغي خلطه بهذا التشغيل. أدلة `ggg-22` الحالية تشير إلى مشروع `RISCV_DE10_LITE` وMAX 10 `10M50DAF484C7G`.

## نقطة الاستئناف التالية — لا تعدّل RTL قبلها
1. فتح TimeQuest على نفس قاعدة بيانات التجميع الحالية.
2. استخراج أسوأ 20 مسار Setup بالتفصيل الكامل، وأسوأ 20 Hold.
3. استخراج تقرير SDC والـunconstrained paths.
4. لكل مسار حرج: تسجيل Startpoint وEndpoint وData Path وCell/Net delays وLogic levels وclock relationship.
5. تحديد ما إذا كانت المسارات تمر عبر DIV/REM أو ALU أو PC/IMEM أو غيرها.
6. بعد فهم المسارات، إعداد خطة إصلاح منفصلة؛ لا تُجرِ Fitter/STA جديداً قبل اعتماد تعديلات القيود أو RTL ومراجعة أثرها.

أوامر Tcl المقترحة في TimeQuest:
```tcl
report_timing -setup -npaths 20 -detail full_path -panel_name "Worst 20 Setup Paths"
report_timing -hold -npaths 20 -detail full_path -panel_name "Worst 20 Hold Paths"
report_unconstrained_paths -panel_name "Unconstrained Paths"
report_sdc -panel_name "SDC Constraints Review"
```

احفظ المخرجات في `ggg-23` وارفعها إلى Dropbox.

## حالة التحقق وحدود الادعاء
- PASS: Quartus A&S وFitter وAssembler أكملت دون أخطاء وفق السجل.
- FAIL / NOT MET: Setup timing requirements عند 50 MHz.
- OPEN: تصحيح SDC، تغطية I/O delays، تفسير التحذيرات، وتحسين المسار الحرج.
- NOT VERIFIED: برمجة DE10-Lite وتشغيل اللوحة الفعلية، sensor physical test، timing closure، وفتح/فحص كل موجات Questa WLF.
- لا توجد تعديلات RTL أو SDC أو QSF منفذة ضمن هذا التحديث.
- لا يتم دمج PR #17 ولا تغيير base branch أو `main`.

## حالة GitHub المرجعية عند نقطة التوقف
- Repository: `alguniedabdalluh-debug/-RISCV`.
- Branch: `hardening/trap-illegal-mei-priority-20261211`.
- Head قبل إضافة هذا التقرير: `76ab884fb929d8e4b321a4e7fe6b73e0b3d5c00f`.
- CI #889 / Run ID `48776295997` على هذا الرأس اكتمل `success`.
- PR #17 ما زال Draft / Open / Not merged، وقاعدته `feature/mmio-i2c-controller`؛ لا تغيّرها.

## ملفات مرجعية
- Dropbox evidence: `ggg-22.txt`, `quartus_files_inventory.txt`, `RISCV_DE10_LITE.map.rpt`, `RISCV_DE10_LITE.fit.rpt`, `RISCV_DE10_LITE.sta.rpt`, `RISCV_DE10_LITE.qsf`.
- GitHub report: `docs/QUARTUS_DE10_LITE_FULL_COMPILATION_2026-12-11_AR.md`.
