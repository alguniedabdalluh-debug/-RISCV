# التحقق المحلي باستخدام Questa — RV32IM

**تاريخ التنفيذ:** 11 ديسمبر 2026  
**بيئة التشغيل:** Windows PowerShell، Questa Altera Starter FPGA Edition 2025.2  
**مجلد العمل:** `D:\RV32IM_Graduation_Package_CI882`  
**مرجع الأدلة:** سجلات المستخدم `ggg-6.txt` إلى `ggg-14.txt`، مع اعتماد سجل `ggg-14.txt` لحسم اختبار Integration.  
**نوع الدليل:** تشغيل محلي فعلي أُجري على جهاز المستخدم، وليس تشغيلًا نفّذه GitHub Actions أو المساعد.

> هذا التقرير يوثق نطاق الاختبارات المحددة التي شُغّلت. لا يمثل إثباتًا شاملاً لصحة النواة، ولا يثبت تشغيل Quartus أو برمجة لوحة DE10-Lite.

## 1. الحكم التنفيذي

نجحت اختبارات Questa الخمسة المحددة، كلٌ على حدة، ثم اكتمل مشغل المجموعة `run_all.do` لجميع العمليات الخمس. السجلات النهائية تعرض علامات PASS ولا تعرض أخطاء محاكاة. ظهرت تحذيرات تحسين مرتبطة بخيار `+acc` في سجلات التشغيل، ولم تمنع نجاح المحاكاة.

## 2. نتائج الاختبارات الفردية

| الاختبار | دليل النجاح المرصود | الأخطاء | التحذيرات | الحكم |
|---|---|---:|---:|---|
| I²C Master MMIO | PASS لاختبارات masks/strobes وSTART/repeated START/STOP وعمليات القراءة/الكتابة وACK/NACK وclock stretching وtimeouts وreset وIRQ/W1C | 0 | 1 | PASS |
| I²C Input Filter | PASS لرفض نبضات 20 ns و40 ns عند 50 MHz وقبول التحولات المستقرة | 0 | 1 | PASS |
| RV32 MMIO/I²C Integration | PASS لبرنامج CPU، عنوان حساس 7-bit، register pointer، repeated START، RXDATA، peripheral IRQ، ISR W1C وMRET | 0 | 1 | PASS |
| RV32IM/Zicsr Core Smoke | PASS؛ سجل retirement monitor عدد 45 حدث تقاعد، 0 traps | 0 | 1 | PASS |
| FPGA Compact Demo | PASS لذاكرة logic ROM/RAM ذات 64 كلمة، الحساب، آخر عنوان SW/LW، byte/halfword lanes، reset وRAM retention | 0 | 1 | PASS |

### دليل Integration الحاسم — ggg-14.txt

السجل يعرض:

```text
INFO CPU/I2C: sensor transaction complete, x5=0000005a
INFO CPU/I2C: trap_count=1 mcause=8000000b pc=800000dc
PASS RV32 MMIO/I2C integration: CPU firmware, 7-bit sensor address,
register pointer, repeated START, RXDATA, peripheral IRQ, ISR W1C and MRET
** Note: $finish : tb/tb_rv32_mmio_i2c_demo_top.sv(78)
PASS: RV32 MMIO/I2C integration Questa run
Errors: 0, Warnings: 1
```

كان فحص `ggg_13.txt` السابق قد سجل `PASS marker=False` بسبب عدم تطابق نمط البحث النصي مع صيغة علامة PASS الفعلية. سجل `ggg-14.txt` يعرض علامة PASS نفسها صراحة، ولذلك حُسمت الملاحظة على أنها false negative في أداة التدقيق، لا فشلًا في المحاكاة.

## 3. تشغيل المجموعة

سجل `ggg-12.txt` يعرض:

```text
PASS: all five Questa test processes completed successfully
```

وبذلك اكتمل تشغيل العمليات الخمس المستقلة التي يستدعيها `run_all.do`. لا يعرض سجل المجموعة المقدم قيمة PowerShell النهائية `$LASTEXITCODE` بصورة مستقلة؛ لذلك يستند الحكم إلى علامات نجاح العمليات الفرعية والسجلات الفردية، لا إلى افتراض قيمة exit code غير معروضة.

## 4. سجلات WLF

أظهر التدقيق المحلي وجود ملفات WLF الخمسة وبأحجام غير صفرية:

| الملف | الحجم |
|---|---:|
| `i2c_master_mmio.wlf` | 57,344 bytes |
| `i2c_input_filter.wlf` | 49,152 bytes |
| `rv32_i2c_integration.wlf` | 892,928 bytes |
| `core_smoke.wlf` | 49,152 bytes |
| `fpga_demo.wlf` | 49,152 bytes |

هذا يثبت وجود الملفات وحجمها فقط. لم يتضمن التدقيق المقدم فتح كل WLF أو فحص بنيتها الداخلية أو مراجعة الموجات يدوياً؛ لذلك لا نصف الموجات بأنها validated بالكامل.

## 5. تعديلات بيئة التشغيل المحلية

وثّق المستخدم التغييرات التالية لتجاوز سلوكيات تشغيل Questa:

1. نقل `onfinish final` إلى ما بعد أمر `vsim` في ملفات DO الخمسة؛ إذ كان وضعه قبله يؤدي إلى رسالة `onfinish may only be used after elaboration`.
2. إزالة `onbreak` من ملفات DO المعنية؛ لأن Questa كان يرجع exit code غير ناجح بعد وصول testbench إلى `$finish` وعرض PASS.
3. في نسخة العمل المحلية من `rtl/rv32_mmio_i2c_demo_top.sv`، غُيّر RAM write process من `always_ff @(posedge clk)` إلى `always @(posedge clk)` لتجاوز خطأ Questa `vopt-7061` الناتج عن وجود تهيئة ذاكرة في `initial/$readmemh` مع الكتابة في `always_ff`. أظهر `Compare-Object` أن الفرق المسجل في هذا الملف كان هذا التغيير وحده.

**تنبيه تتبع مهم:** هذه تعديلات محلية موثقة من سجلات المستخدم، ولا يعني هذا التقرير أنها نُقلت إلى GitHub أو إلى نسخة ZIP في المكتبة. يجب مراجعة هذه الفروق ومزامنتها عمداً في خطوة منفصلة قبل اعتمادها كجزء من المصدر الرسمي. لا تستبدل نسخ RTL أو DO في المستودع اعتماداً على هذا التقرير وحده.

## 6. حدود ما تثبته النتائج

- تثبت النتائج نجاح هذه الاختبارات الخمسة المحددة على Questa 2025.2 وفق سجلات التشغيل.
- اختبار Integration يثبت مسار I²C مع CPU ومصدر المقاطعة وISR وW1C وMRET ضمن testbench المحدد؛ لا يثبت UART ISR.
- اختبار Core Smoke يثبت 45 retirement events و0 traps في ذلك الاختبار، لا كل ISA أو كل حالات الاستثناء.
- FPGA Compact Demo هو محاكاة testbench، وليس synthesis أو fitting ولا تشغيل لوحة فعلية.
- هذه النتائج لا تثبت Quartus Analysis & Synthesis أو Fitter أو TimeQuest، ولا timing closure، ولا DE10-Lite hardware bring-up.
- لا تحل هذه النتائج البنود الهندسية المفتوحة المسجلة في المراجعة المستقلة، مثل BRAM mapping أو external I/O timing constraints أو full-core formal/ACT.

## 7. مرجع CI منفصل

CI #884 (Run ID `48754618901`) على الرأس `2d0bef595d5e0b200012813f7244debf3e587240` اكتمل بنجاح في الوظائف التسع، بما فيها Icarus simulation وVerilator lint وYosys structural check وFormal CSA invariant وDII/Sail وFPGA demo وDE10-Lite wrapper وpackage-release. هذه نتيجة مستقلة عن تشغيل Questa المحلي ولا ينبغي دمج أدلتها في سجل Questa.

- CI #884: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48754618901
- CI #884 tested head: https://github.com/alguniedabdalluh-debug/-RISCV/commit/2d0bef595d5e0b200012813f7244debf3e587240
