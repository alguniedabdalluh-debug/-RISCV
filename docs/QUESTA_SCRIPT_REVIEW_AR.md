# مراجعة ملفات Questa DO — تدقيق ساكن ونتيجة التحقق

**التاريخ:** 2026-12-08  
**الفرع:** `audit/engineering-audit-2026-12-08`  
**نطاق المراجعة:** ملفات التشغيل داخل `quartus_simulation/sim/questa/` واعتماديات RTL وtestbench وfirmware ذات الصلة.

## 1. الخلاصة التنفيذية

تمت مراجعة ملفات التشغيل الخمسة ومقارنتها بملفات RTL وtestbench وfirmware الموجودة في الفرع. ظهرت مشكلة عملية مؤكدة من قراءة تدفق الملفات: بعض testbenches تفتح ملفات داخل `build/`، لكن ملفات DO لم تكن تنشئ المجلد قبل بدء المحاكاة. كان ذلك قد يؤدي إلى فشل فتح VCD أو CSV حتى لو كانت ترجمة SystemVerilog صحيحة.

أُصلحت ملفات DO لتنشئ `build/`، وتتحقق من ملفات الإدخال، وتحفظ Transcript وWLF مستقلين لكل تشغيل. أُضيف فحص Python ساكن إلى CI للتحقق من مسارات المصادر والـfirmware وأسماء وحدات الاختبار.

**لم يتم تشغيل Questa فعليًا في هذه الجلسة.** لذلك لا توجد نتيجة PASS من Questa ولا يجوز اعتبار هذه المراجعة إثباتًا لتوافق scripts مع إصدار محدد من المحاكي.

## 2. ملفات التشغيل ومطابقتها

| الملف | وحدة الاختبار | مصادر الترجمة | firmware / ملفات مساعدة |
|---|---|---|---|
| `run_i2c.do` | `tb_i2c_master_mmio` | `i2c_master_mmio.sv` + testbench | لا يحتاج firmware |
| `run_integration.do` | `tb_rv32_mmio_i2c_demo_top` | Booth + CPU + I2C + wrapper + testbench | `firmware/i2c_mmio_demo.hex` |
| `run_core_smoke.do` | `tb_top` | Booth + CPU + retirement monitor + testbench | monitor يكتب `build/retirement_trace.csv` |
| `run_fpga_demo.do` | `tb_fpga_demo_top` | Booth + CPU + FPGA demo top + testbench | `firmware/demo.hex` |
| `run_all.do` | الاختبارات الأربعة السابقة | يجمع كل وحدات RTL والـtestbenches المطلوبة | يحتاج ملفي firmware |

## 3. التعديلات المنفذة

1. إضافة `file mkdir build` قبل أي عملية محاكاة أو فتح ملفات نتائج.
2. إضافة فحوص مسبقة لوجود ملفات RTL وtestbench وfirmware المطلوبة، مع رسالة واضحة إذا لم يبدأ التشغيل من جذر المستودع.
3. إنشاء Transcript منفصل لكل ملف تشغيل داخل `build/`.
4. تخصيص WLF منفصل لكل محاكاة حتى لا تطغى نتائج تشغيل على نتائج تشغيل آخر.
5. تفعيل تسجيل الإشارات باستخدام `log -r /*` أثناء كل اختبار.
6. إزالة خيار `-c` من أوامر `vsim` الداخلية داخل ملفات DO؛ فهو خيار لوضع التشغيل عند الاستدعاء الأول، ولا يُطبّق عند استدعاء `vsim` من داخل جلسة محاكي قائمة. يبقى `-c` في أمر التشغيل الخارجي الموثق في README.
6. إضافة معالجة لأخطاء أوامر Questa والمقاطعة.
7. تحديث `.gitignore` لاستبعاد `build/` و`work/` وملفات `.wlf` وTranscript.
8. إضافة `scripts/check_questa_scripts.py` إلى CI لفحص مسارات الملفات وأسماء الـtop-level testbench.

لم يتم تعديل ملفات RTL أو testbench أو firmware في هذه الخطوة.

## 4. الملفات التي تتطلب مراجعة سلوكية عند تشغيل المحاكي

- `tb/tb_i2c_master_mmio.sv` يكتب VCD إلى `build/i2c_master_mmio.vcd`.
- `tb/tb_rv32_mmio_i2c_demo_top.sv` يكتب VCD إلى `build/rv32_mmio_i2c_demo.vcd` ويقرأ صورة firmware الخاصة بتكامل I2C.
- `tb/rv32_retirement_trace_monitor.sv` يفتح CSV عند `build/retirement_trace.csv`.
- `rtl/rv32_fpga_demo_top.sv` يقرأ `firmware/demo.hex`.
- `rtl/rv32_mmio_i2c_demo_top.sv` يقرأ `firmware/i2c_mmio_demo.hex` وفق قيمة parameter الافتراضية، كما يحددها testbench صراحة.

هذه المطابقة تثبت وجود الملفات ومساراتها في شجرة المستودع، لكنها لا تثبت أن Questa يقبل كل construct أو أن المحاكاة تمر.

## 5. حدود التحقق والأدلة

| نوع التحقق | الحالة |
|---|---|
| مراجعة ساكنة لملفات DO واعتمادياتها | منفذة |
| فحص آلي لمسارات المصادر والـfirmware | أضيف إلى GitHub Actions؛ النتيجة النهائية تنتظر اكتمال التشغيل |
| ترجمة SystemVerilog بواسطة Questa `vlog` | لم تنفذ |
| تشغيل testbenches في Questa `vsim` | لم ينفذ |
| مراجعة WLF/VCD الناتج من Questa | لا توجد نتائج بعد |
| Quartus Analysis & Synthesis | لم ينفذ |
| Quartus Fitter / TimeQuest | لم ينفذ؛ جهاز FPGA وقيوده غير محددة |
| توليد SOF أو برمجة لوحة فعلية | لم ينفذ |

### سبب تعذر تشغيل Questa هنا

- لا تتوفر أوامر `vsim` و`vlog` و`vlib` في بيئة التنفيذ الحالية.
- لا يوجد جهاز متصل عبر SentinelX لتنفيذ المحاكاة على محطة عمل.
- لا توجد Droplets متاحة في حساب DigitalOcean المتصل.
- لم يتم إنشاء خادم مدفوع أو تثبيت أدوات تجارية دون موافقة المستخدم.

## 6. خطوات التشغيل المطلوبة لإغلاق هذا البند

من جذر المستودع في محطة عمل مثبت عليها Questa:

```bash
vsim -version
python3 scripts/check_questa_scripts.py
vsim -c -do quartus_simulation/sim/questa/run_all.do
```

بعد التشغيل يجب مراجعة:
- `build/questa_run_all.log`
- `build/questa_i2c.log`
- `build/questa_integration.log`
- `build/questa_core_smoke.log`
- `build/questa_fpga_demo.log`
- ملفات `.wlf` و`.vcd` و`retirement_trace.csv` الناتجة.

يجب تسجيل إصدار Questa، ونتيجة كل اختبار، وأي تحذيرات أو أخطاء كما ظهرت، دون إخفائها. لا يُغلق هذا البند إلا بعد فحص سجلات التشغيل الفعلية.

## 7. حماية الفروع

كل التغييرات في هذا التدقيق استهدفت `audit/engineering-audit-2026-12-08` فقط. لم يُجر تعديل على `main` ولم يتم دمج PR #17.
