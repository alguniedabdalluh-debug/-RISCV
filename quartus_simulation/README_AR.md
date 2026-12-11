# تحديث 11 ديسمبر 2026

- CI #807 اجتاز 7/7 وظائف على مرجع المصدر \`f8c6b1117a7f2226f78e0a3d5af4131f2695ad71\`.
- تم إضافة فحص ساكن لمشروعي Quartus الاثنين، ويتأكد من top وRTL sources وHEX وIMEM_INIT_FILE.
- يحدد QSF المتداخل \`IMEM_INIT_FILE="../../firmware/i2c_mmio_demo.hex"\`.
- static checker لا يشغّل Quartus. لا يوجد هنا سجل Analysis & Synthesis/Fitter/TimeQuest جديد، ولا يثبت تشغيل Questa أو وجود WLF.
- أبقِ المشاريع board-neutral حتى تحديد FPGA/device/pins/I/O standards/SDC.

التقرير: \`docs/PROJECT_PROGRESS_AND_EXECUTION_PLAN_AR_2026-12-11.md\`.

---

# حزمة إعداد Quartus ومحاكاة Questa

هذه الحزمة موجودة على فرع التدقيق فقط. لم يتم تعديل ملفات RTL أو دمج أي تغيير في `main`.

## متطلبات التشغيل

- Questa Intel FPGA Starter Edition أو Questa/ModelSim متوافق مع SystemVerilog.
- صلاحية تشغيل المحاكي والترخيص المناسب لإصدارك.
- تشغيل الأوامر من **جذر المستودع** حتى تُحل مسارات RTL وملفات firmware كما هي.
- Python 3 لتشغيل فحص الاتساق الساكن الاختياري.

## تشغيل الاختبارات

من جذر المستودع:

```bash
vsim -c -do quartus_simulation/sim/questa/run_all.do
```

يشغّل الملف الرئيسي كل اختبار في **عملية Questa مستقلة** وينتظر رمز خروجها قبل الانتقال إلى الاختبار التالي. هذا ضروري لأن testbenches تستخدم `$finish`، ووضع سطر الأوامر ينهي عملية المحاكي عند استدعائه. عند فشل أي عملية يتوقف المشغّل ويحدد ملف سجلها.

الاختبارات الأربعة التي يشغّلها الملف الرئيسي:

1. `tb_i2c_master_mmio` — اختبار وحدة I2C المستقلة.
2. `tb_rv32_mmio_i2c_demo_top` — تكامل CPU + MMIO + I2C + نموذج الحساس.
3. `tb_top` — اختبار CPU الموجّه مع retirement trace.
4. `tb_fpga_demo_top` — اختبار النظام التجريبي المختصر وذاكرة ROM/RAM.

يمكن تشغيل اختبار منفرد:

```bash
vsim -c -do quartus_simulation/sim/questa/run_i2c.do
vsim -c -do quartus_simulation/sim/questa/run_integration.do
vsim -c -do quartus_simulation/sim/questa/run_core_smoke.do
vsim -c -do quartus_simulation/sim/questa/run_fpga_demo.do
```

تقوم ملفات DO بإنشاء `build/` تلقائيًا، والتحقق من وجود ملفات المصدر وملفات firmware قبل الترجمة، وحفظ Transcript منفصل وملف WLF لكل اختبار. بعد انتهاء كل testbench، تفحص script الـTranscript بحثًا عن Fatal/FAIL/Error وتتحقق من وجود PASS marker المحدد قبل إرجاع رمز نجاح. يشغّل `run_all.do` كل اختبار في عملية منفصلة ويتوقف إذا فشل أي اختبار. كما تنتج بعض testbenches ملفات VCD وCSV الخاصة بها. المخرجات محلية ومضافة إلى `.gitignore`.

## فحص الاتساق قبل تشغيل Questa

```bash
python3 scripts/check_questa_scripts.py
```

هذا الفحص يتحقق من وجود ملفات RTL وtestbench وfirmware المشار إليها، ومن تطابق أسماء وحدات الاختبار مع الـtop-level المحدد في ملفات DO. **لا يشغّل Questa ولا يثبت توافق الـscripts مع إصدار المحاكي**؛ يلزم تشغيل الأمر السابق في بيئة Questa فعلية للحصول على دليل محاكاة. راجع [تقرير التدقيق الساكن لملفات Questa](../docs/QUESTA_SCRIPT_REVIEW_AR.md) لتفاصيل الاعتماديات والقيود.

## حالة التحقق الحالية

- مراجعة ساكنة لمسارات الملفات واعتماديات الترجمة: أُنجزت.
- إصلاح إنشاء مجلد `build/` وحفظ Transcript وWLF منفصل لكل اختبار: أُضيف إلى scripts.
- فحص CI للاتساق الساكن: اجتاز CI #741 بنتيجة 7/7 على رأس `b6c854d1814ca5eb5656cff1c74ec10380f51942`. يظل هذا فحصًا ساكنًا ولا يعني تشغيل Questa فعليًا.
- تشغيل Questa الفعلي: **لم يُنفّذ بعد**؛ لا توجد في جلسة العمل الحالية أداة `vsim/vlog/vlib` ولا جهاز متصل عبر SentinelX ولا Droplet متاح. لا تُعامل هذه الحزمة على أنها اجتازت Questa قبل تشغيلها فعليًا.

## فتح Quartus

افتح `quartus_simulation/quartus/RISCV_I2C_Demo.qpf`. المشروع محايد عن اللوحة ويحدد top-level ومصادر RTL. لا توجد `DEVICE` أو pin assignments أو I/O standards أو SDC لأن موديل اللوحة لم يُحسم. لا تشغّل Fitter أو TimeQuest ولا تولّد SOF قبل تحديد الجهاز وتوثيق القيود الفعلية.

## تحذيرات تقنية معروفة

- توجد رسائل Icarus غير قاتلة مرتبطة بـconstant-select و`always @*` في بعض مصفوفات CSA.
- صورة firmware الخاصة بتكامل I2C تحوي 66 كلمة، بينما ROM الافتراضية 128 كلمة؛ بقية الكلمات تُهيّأ إلى NOP في wrapper.
- واجهة ذاكرة المعالج combinational، ولذلك يجب تقييم قابلية التنفيذ على FPGA بعد اختيار الجهاز، خصوصًا من ناحية استنتاج BRAM.
- محاكاة RTL الرقمية لا تثبت التوقيت الفيزيائي أو سلامة مستويات الجهد أو pull-up أو نجاح التوصيل على لوحة فعلية.

## سجل CI المرجعي السابق

CI #671 اجتاز 7/7 على commit `4cad0633ea20a1fdc9f2eab4bcb1e8b1174295c7`:
https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47953609231

هذا سجل سابق لاختبارات Icarus/Verilator/Yosys/DII وغيرها، وليس نتيجة تشغيل Questa.


## تحديث رأس التدقيق — CI #741

اكتمل [CI #741 بنتيجة 7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48009461881). كما أُصلح QSF الخاص بمشروع I²C بإضافة `../../rtl/uart_mmio.sv` و`../../firmware/i2c_mmio_demo.hex`. لم يجر تشغيل Questa أو Quartus فعليًا. لا يزال DEVICE وPIN وI/O standards وSDC غير محددة حتى اختيار اللوحة.
