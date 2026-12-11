# تحديث 11 ديسمبر 2026 — إضافة هدف DE10-Lite

- CI #853 اجتاز ثماني وظائف تحقق ووظيفة package-release بنجاح على الرأس \`7096755fcf20a8c6c6ba3ae8d95d46f3d2b1c910\`.
- يفحص preflight الساكن المشروعين العامّين وهدف DE10-Lite: top وRTL وHEX وIMEM_INIT_FILE والجهاز و17 pin assignments ومعايير I/O وSDC.
- يحدد QSF المتداخل \`IMEM_INIT_FILE="../../firmware/i2c_mmio_demo.hex"\`.
- static checker لا يشغّل Quartus. لا يوجد هنا سجل Analysis & Synthesis/Fitter/TimeQuest جديد، ولا يثبت تشغيل Questa أو وجود WLF.
- يوجد هدف DE10-Lite محدد بالجهاز 10M50DAF484C7G؛ لا تزال المشاريع العامة الأخرى board-neutral.

التقرير: \`docs/PROJECT_PROGRESS_AND_EXECUTION_PLAN_AR_2026-12-11.md\`.

---

# حزمة إعداد Quartus ومحاكاة Questa

هذه الملفات والتحديثات موجودة على فرع العمل `hardening/hdl-cross-simulator-20261211`. لم أجر أي تعديل على `main` ولم أدمج PR #17.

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

الاختبارات الخمسة التي يشغّلها الملف الرئيسي:

1. `tb_i2c_master_mmio` — اختبار وحدة I2C المستقلة.
2. `tb_i2c_input_filter` — اختبار رفض نبضات SDA/SCL القصيرة وقبول المستويات المستقرة.
3. `tb_rv32_mmio_i2c_demo_top` — تكامل CPU + MMIO + I2C + نموذج الحساس.
4. `tb_top` — اختبار CPU الموجّه مع retirement trace.
5. `tb_fpga_demo_top` — اختبار النظام التجريبي المختصر وذاكرة ROM/RAM.

يمكن تشغيل اختبار منفرد:

```bash
vsim -c -do quartus_simulation/sim/questa/run_i2c.do
vsim -c -do quartus_simulation/sim/questa/run_i2c_filter.do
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
- فحص CI للاتساق الساكن: اجتاز CI #852 على الرأس `5bbb9de16d19884f1bc564e4c94a9d59a89d8929`، بما في ذلك 6 ملفات DO وإغلاق اعتماديات RTL وtestbench والـfirmware. يظل هذا فحصًا ساكنًا ولا يعني تشغيل Questa فعليًا.
- تشغيل Questa الفعلي: **لم يُنفّذ بعد**؛ لا توجد في جلسة العمل الحالية أداة `vsim/vlog/vlib` ولا جهاز متصل عبر SentinelX ولا Droplet متاح. لا تُعامل هذه الحزمة على أنها اجتازت Questa قبل تشغيلها فعليًا.

## فتح Quartus

**للهدف المطلوب DE10-Lite:** افتح `RISCV_DE10_LITE.qpf` من جذر المستودع. يحدد المشروع الجهاز `10M50DAF484C7G`، وتوصيلات الساعة والأزرار والمفاتيح والـLEDs وArduino UART/I2C، وملف SDC بساعة 50MHz ومسارات الإدخال غير المتزامنة. راجع `quartus_simulation/DE10_LITE_BOARD_TARGET_AR.md` لتوصيلات الأرجل والاحتياطات الكهربائية وحدود التوقيت.

يبقى المشروعان `RISCV_FPGA_Demo.qpf` و`quartus_simulation/quartus/RISCV_I2C_Demo.qpf` board-neutral كخيارات عامة. لا يعني وجود QSF/SDC أن Quartus قد شُغّل؛ يلزم على جهاز المستخدم تشغيل Analysis & Synthesis وFitter وTimeQuest ومراجعة كل التحذيرات والمسارات غير المقيدة.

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

اكتمل [CI #741 بنتيجة 7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48009461881). كما أُصلح QSF الخاص بمشروع I²C بإضافة `../../rtl/uart_mmio.sv` و`../../firmware/i2c_mmio_demo.hex`. لم يجر تشغيل Questa أو Quartus فعليًا. هذا النص يصف الحالة التاريخية قبل إضافة هدف DE10-Lite؛ راجع تحديث هدف اللوحة في نهاية الملف.


## تحديث هدف DE10-Lite — 11 ديسمبر 2026

- أضيف RISCV_DE10_LITE.qpf/.qsf والجهاز المحدد 10M50DAF484C7G.
- أضيف top-level فعلي rv32_de10_lite_top يربط الساعة 50MHz وKEY0 reset وSW0 IRQ وLEDR وUART وI2C المفتوح المصرف.
- أضيف constraints/DE10_LITE.sdc بساعة 20ns واستثناءات للمدخلات غير المتزامنة حتى أول مرحلة مزامنة فقط.
- أضيف اختبار HDL مستقل للغلاف الفيزيائي مع BFM للمستشعر، ويُشغّل في Icarus/Verilator CI.
- لا يوجد ادعاء بتشغيل Quartus أو نجاح Fitter/TimeQuest أو برمجة لوحة حقيقية. يلزم فحص تقارير Quartus على جهاز المستخدم، خصوصًا unconstrained I/O paths وpull-ups الخارجية.

ملاحظة مرجعية: عند ساعة DE10-Lite البالغة 50MHz يستخدم مرشح SDA/SCL أربع عينات متتالية (80ns) لضمان رفض النبضات الأقصر من 50ns، وفق متطلب tSP لوضع Fast-mode في NXP UM10204. اختبار هذا المرشح مستقل ويعمل في Icarus وVerilator.

فاحص ما قبل Quartus يتحقق الآن من المشروعين العامّين ومن مشروع DE10-Lite المستهدف: رقم الجهاز، 17 تعيينًا للأرجل، معايير I/O، مسار SDC، مصادر RTL وصورة firmware، بالإضافة إلى وجود سمات مزامنة CDC ومرشح I2C الرقمي.


## تحديث 11 ديسمبر 2026 — مرشح I2C وهدف DE10-Lite

أضيف اختبار Questa مستقل لمرشح SDA/SCL باسم run_i2c_filter.do، وأُدرج ضمن run_all.do ليصبح عدد عمليات Questa المنفصلة خمسًا. يتحقق الاختبار من رفض نبضات 20ns و40ns عند 50MHz وقبول التحولات المستقرة. فاحص check_questa_scripts.py يتحقق من الاعتماديات والـtop والمكتبة وWLF لهذا الاختبار أيضًا.

حزمة المصدر المجمعة تشمل الآن RISCV_DE10_LITE.qpf/.qsf وconstraints/DE10_LITE.sdc، بالإضافة إلى مشروعي Quartus العامّين. لا يزال تشغيل Questa الفعلي وQuartus Analysis & Synthesis/Fitter/TimeQuest على جهاز المستخدم مطلوبًا؛ لم تُنتج هذه التحديثات سجل WLF فعليًا.

تم تضمين سكربت run_i2c_filter.do في الفحص الساكن وفي حزمة المصدر؛ تحقق CI من خمسة ملفات DO مستقلة، مع اعتماديات RTL وملفات testbench وWLF لكل اختبار.


## تحديث التحقق المتكامل — CI #852

- [CI #852 — 8 وظائف تحقق ناجحة](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48719296527) على الرأس `5bbb9de16d19884f1bc564e4c94a9d59a89d8929`.
- اجتاز Icarus اختبار أولوية استثناءات load/store المتزامنة على MEI، إضافة إلى regression المعالج وMMIO وC/GCC وPC-control.
- اجتاز Verilator lint واختبار المقاطعات المتزامنة؛ واجتاز غلاف DE10-Lite الرقمي واختبارات FPGA demo.
- اجتاز Yosys وBooth CSA invariant وDII وSail RVFI-DII.
- وظيفة package-release كانت skipped لأن شرطها يقتصر على PR من فرع التدقيق القديم؛ لم تُنشأ ZIP جديدة في هذا التشغيل.
- لم يُشغّل Questa أو Quartus فعلياً. يلزم تشغيل `run_all.do` على Questa، وفتح `RISCV_DE10_LITE.qpf` وتشغيل Analysis & Synthesis/Fitter/TimeQuest على محطة Quartus.


## حزمة الإصدار المعتمدة من CI #853

- [CI #853 — جميع الوظائف ناجحة](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749).
- [حزمة Quartus/Questa ZIP (222 ملفاً) مع SHA-256](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749/artifacts/16490122875).
- اسم الملف: `RV32IM_QUARTUS_QUESTA_CI_7096755fcf20a8c6c6ba3ae8d95d46f3d2b1c910.zip`.
- SHA-256: `d7520d1863a84804b60e8dcb01cf96ed3d3b2a563f19424e93dc37d73feef3bb`.
- الحزمة مبنية من نفس رأس الفرع الذي اجتاز Icarus وVerilator وYosys وDII وSail وغلاف DE10-Lite؛ package-release نجح.
- هذا يثبت إنشاء الحزمة وفحوصها الساكنة فقط؛ لا يثبت تشغيل Questa أو Quartus فعلياً ولا برمجة DE10-Lite.
