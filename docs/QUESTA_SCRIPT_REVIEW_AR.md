# مراجعة ملفات Questa DO — تدقيق ساكن ونتيجة التحقق

**التاريخ:** 2026-12-08  
**الفرع:** `audit/engineering-audit-2026-12-08`  
**نطاق المراجعة:** ملفات التشغيل الخمسة داخل `quartus_simulation/sim/questa/` واعتماديات RTL وtestbench وfirmware.

## 1. الخلاصة التنفيذية

تمت مراجعة ملفات التشغيل ومقارنتها بملفات RTL وtestbench وfirmware الفعلية في الفرع. كُشفت ثلاث نقاط مهمة قبل اعتبار حزمة Questa جاهزة:

1. بعض testbenches تفتح ملفات VCD/CSV داخل `build/`، بينما scripts لم تكن تنشئ المجلد قبل المحاكاة.
2. الاختبارات تستدعي `$finish`. دليل Questa يوضح أن سلوك الإنهاء في وضع سطر الأوامر قد ينهي عملية المحاكي؛ لذلك لا يصح وضع الاختبارات الأربعة في جلسة واحدة وافتراض استمرار التنفيذ بعد الاختبار الأول.
3. لا ينبغي الاعتماد على رمز خروج عملية المحاكي وحده لإعلان نجاح الاختبار؛ لذلك تتحقق scripts من transcript نفسه: يجب ألا يحتوي على Fatal/FAIL/Error، ويجب أن يحتوي على PASS marker المتوقع من testbench.

أُصلحت هذه النقاط في ملفات DO، وأضيف فحص Python ساكن إلى GitHub Actions. **لم يتم تشغيل Questa فعليًا في هذه الجلسة**؛ لا توجد نتيجة PASS من Questa حتى الآن.

## 2. مطابقة ملفات التشغيل

| الملف | وحدة الاختبار | مصادر الترجمة | ملفات مساعدة |
|---|---|---|---|
| `run_i2c.do` | `tb_i2c_master_mmio` | I2C RTL + testbench | VCD إلى `build/i2c_master_mmio.vcd` |
| `run_integration.do` | `tb_rv32_mmio_i2c_demo_top` | Booth + CPU + I2C + wrapper + testbench | `firmware/i2c_mmio_demo.hex` وVCD |
| `run_core_smoke.do` | `tb_top` | Booth + CPU + retirement monitor + testbench | CSV إلى `build/retirement_trace.csv` |
| `run_fpga_demo.do` | `tb_fpga_demo_top` | Booth + CPU + FPGA demo top + testbench | `firmware/demo.hex` |
| `run_all.do` | المشغّل التجميعي | يشغّل ملفات DO الأربعة في عمليات منفصلة | ينتظر كل عملية ويتوقف عند الفشل |

## 3. التعديلات المنفذة

1. إضافة `file mkdir build` قبل الترجمة والمحاكاة وفتح ملفات النتائج.
2. إضافة فحوص مسبقة لوجود ملفات RTL وtestbench وfirmware، مع رسالة واضحة عند التشغيل من خارج جذر المستودع.
3. إنشاء Transcript منفصل لكل اختبار وWLF منفصل لكل محاكاة، مع تسجيل الإشارات باستخدام `log -r /*`.
4. إزالة خيار `-c` من أوامر `vsim` الداخلية؛ يبقى `-c` في أمر التشغيل الخارجي من الطرفية فقط.
5. ضبط `onfinish final` داخل ملفات DO لضمان تنفيذ SystemVerilog final blocks قبل متابعة أو إنهاء التشغيل.
6. إضافة `onElabError` و`onerror` و`onbreak` لمعالجة أخطاء الترجمة/الإعداد/المقاطعة.
7. بعد `run -all`، تغلق scripts ملف Transcript وتقرأ محتواه، ثم تفشل برمز خروج غير صفري عند ظهور Fatal أو FAIL أو أخطاء، أو عند غياب PASS marker المتوقع.
8. تحويل `run_all.do` إلى مشغّل لعمليات Questa مستقلة باستخدام Tcl `exec`؛ ينتظر كل اختبار قبل بدء التالي ويتوقف عند فشل أي واحد.
9. تحديث `.gitignore` لاستبعاد `build/` و`work/` وملفات `.wlf` وTranscript.
10. إضافة `scripts/check_questa_scripts.py` إلى CI للتحقق من مسارات المصادر والـfirmware، أسماء الوحدات، ووجود PASS markers في testbenches.

لم يتم تعديل ملفات RTL أو firmware. لم تتغير وظائف المعالج أو متحكم I2C. التغييرات في هذه الخطوة تخص scripts وفحصها وتوثيقها.

## 4. PASS markers التي يتحقق منها كل testbench

- I2C: `PASS I2C MMIO master:`
- التكامل: `PASS RV32 MMIO/I2C integration:`
- CPU smoke: `PASS: RV32IM/Zicsr directed smoke test`
- FPGA demo: `PASS FPGA compact demo:`

هذا يمنع إعلان النجاح لمجرد أن المحاكي توقف أو أنهى العملية؛ يجب أن تظهر علامة النجاح التي يطبعها testbench بعد اجتياز فحوصه، وألا تظهر علامات الفشل في Transcript.

## 5. حدود التحقق والأدلة

| نوع التحقق | الحالة |
|---|---|
| مراجعة ساكنة لملفات DO واعتمادياتها | منفذة |
| فحص آلي لمسارات المصادر وPASS markers | أضيف إلى GitHub Actions؛ ننتظر اكتمال التشغيل الحالي |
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

## 6. التشغيل المطلوب لإغلاق هذا البند

من جذر المستودع في محطة عمل مثبت عليها Questa:

```bash
vsim -version
python3 scripts/check_questa_scripts.py
vsim -c -do quartus_simulation/sim/questa/run_all.do
```

ملفات النتائج التي يجب مراجعتها:

- `build/questa_run_all.log`
- `build/questa_i2c.log`
- `build/questa_integration.log`
- `build/questa_core_smoke.log`
- `build/questa_fpga_demo.log`
- `build/run_*.driver.log`
- ملفات `.wlf` و`.vcd` و`retirement_trace.csv`.

يجب تسجيل إصدار Questa، ونتيجة كل اختبار، وأي تحذيرات أو أخطاء كما ظهرت. لا يُغلق هذا البند إلا بعد فحص سجلات التشغيل الفعلية.

## 7. حماية الفروع

كل التغييرات في هذا التدقيق استهدفت `audit/engineering-audit-2026-12-08` فقط. لم يُجر تعديل على `main` ولم يتم دمج PR #17.


## تحديث تحقق CI #728 — 8 ديسمبر 2026

اجتاز الرأس `15e3f5ac80d77656c32b2e558b37bb8effb00e1c` فحص GitHub Actions #728 جميع الوظائف 7/7. وفي Icarus job اجتازت خطوة `Validate Questa DO scripts and repository-relative dependencies`؛ وهذا **فحص ساكن للسكريبتات واعتمادياتها فقط**، وليس ترجمة أو تشغيل Questa. ما زالت أوامر `vlog` و`vsim` الفعلية ومراجعة WLF الناتج وQuartus Analysis & Synthesis/Fitter/TimeQuest غير مثبتة.