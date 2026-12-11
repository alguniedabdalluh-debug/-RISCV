# المراجعة الهندسية المستقلة قبل التسليم الجامعي — RV32IM

**تاريخ المراجعة:** 11 ديسمبر 2026  
**مرجع المراجعة:** CI #882، Run ID `48751086206`  
**الفرع:** `hardening/trap-illegal-mei-priority-20261211`  
**الرأس الذي اجتاز CI:** `904f630c8fdaa55ebda44f9f7f9b28d1d7b75f19`  
**النطاق:** مشروع التخرج RV32IM ذي 32 بت فقط. لا تدخل أدلة مشروع CPU16 ذي 14 تعليمة في هذه المراجعة.

> هذه مراجعة مستقلة للأدلة المتاحة وليست شهادة خلو من العيوب أو اعتماداً رسمياً من RISC-V. حالات PASS تعني نجاح الاختبارات المحددة على الرأس المذكور فقط.

## ملحق تحديث الأدلة — 11 ديسمبر 2026

هذا الملحق يحدّث حالة أدوات Questa بعد المراجعة الأصلية المرتبطة بـCI #882، ولا يغيّر النتائج التاريخية لذلك التشغيل.

- CI #884، Run ID `48754618901`، على الرأس `2d0bef595d5e0b200012813f7244debf3e587240`، اكتمل بنجاح في الوظائف التسع (9/9).
- شُغّلت Questa 2025.2 محلياً على جهاز المستخدم، واجتازت الاختبارات الخمسة المحددة: I²C Master MMIO، I²C Input Filter، RV32 MMIO/I²C Integration، RV32IM/Zicsr Core Smoke، وFPGA Compact Demo؛ كما اكتمل `run_all.do` لجميع العمليات الخمس.
- سجل `ggg-14.txt` يؤكد علامة PASS لاختبار Integration، مع `Errors: 0, Warnings: 1`. الملاحظة السابقة في تدقيق `ggg_13.txt` كانت false negative في مطابقة نص علامة PASS.
- ملفات WLF الخمسة موجودة وغير فارغة، لكن لم يثبت فتحها جميعاً أو فحص بنيتها وموجاتها يدوياً.
- تعديلات DO وRAM process التي أجراها المستخدم محلياً موثقة في تقرير Questa المحلي؛ لم تُعتبر تلقائياً متزامنة مع ملفات RTL/DO في المستودع أو ZIP.

التقرير التفصيلي: [التحقق المحلي باستخدام Questa](LOCAL_QUESTA_VALIDATION_2026-12-11_AR.md).


## 1. الحكم التنفيذي

**الحكم: جاهزية مشروطة لتسليم التصميم الرقمي ومحاكاته، وليست جاهزية مثبتة لتسليم نموذج FPGA مادي أو لإعلان اكتمال كل أدوات التنفيذ.**

اجتاز CI #882 الوظائف التسع كلها (9/9): Icarus simulation، Verilator lint، Yosys structural check، Formal CSA invariant، Direct DII، Sail RVFI-DII، FPGA demo simulation، DE10-Lite wrapper simulation، وpackage-release. ويظهر سجل Icarus في التشغيل نفسه خطوات ناجحة لبناء وتشغيل اختبارات Trap/CSR وRV32I/RV32M وUART وI²C وGCC C bare-metal وISR وPC-control end-to-end.

هذا دليل قوي على اكتمال مسار التصميم الرقمي والاختبارات الآلية المحددة. لكنه لا يثبت تشغيل Questa أو Quartus فعلياً، ولا برمجة لوحة أو اختبار حساس مادي، ولا يثبت صحة النواة لكل الحالات الممكنة.

## 2. الأدلة المباشرة التي تمت مراجعتها

### 2.1 تشغيل CI #882

- Run ID: `48751086206`
- Commit: `904f630c8fdaa55ebda44f9f7f9b28d1d7b75f19`
- النتيجة: 9/9 jobs مكتملة بنجاح.
- سجل Icarus يبين نجاح خطوات مستقلة تشمل:
  - Trap/CSR، external interrupt masking، Zicsr، machine counters، MIP permissions، CSR write intent، memory access faults، decoder X-safety وFENCE.
  - RV32I وRV32M واختبارات stress ومرجع Booth الحسابي.
  - UART MMIO وCPU polling TX/RX.
  - I²C MMIO وinput spike filter وdivider rounding وتكامل CPU مع نموذج الحساس.
  - simultaneous external/I²C/UART IRQ regression.
  - بناء وتشغيل برامج GNU RISC-V GCC C bare-metal، وبرنامج I²C ISR، وبرنامج UART Machine ISR.
  - PC-control framing/CRC/recovery، وبناء firmware، وتشغيل اختبار PC-to-CPU-to-I²C sensor protocol end-to-end.
- Verilator أعاد بناء وتشغيل اختبارات UART وI²C والتكامل وتزامن مصادر IRQ.
- Yosys structural check نجح، لكنه لا يمثل Quartus fitting أو توقيت FPGA.
- Formal job يثبت invariant حفظ مجموع carry-save reduction في Booth CSA فقط.
- DII/Sail المقارنة المرجعية محدودة بالـtraces والـsubset المنفذ، وليست ACT أو إثباتاً كاملاً للنواة.

### 2.2 حزمة الإصدار

Artifact الحزمة في التشغيل نفسه:
- ID: `16503712189`
- الاسم: `rv32im-quartus-questa-package-904f630c8fdaa55ebda44f9f7f9b28d1d7b75f19`
- حجم أرشيف Artifact الخارجي: 24,942,193 bytes.
- الحزمة الداخلية التي فُحصت: 377 ملفاً؛ 177 ملف مصدر و199 ملف دليل CI، إضافة إلى manifest.
- نتيجة فحص ZIP وCRC: PASS؛ الملفات المفقودة: صفر؛ اختلافات الحجم/SHA-256 عن manifest: صفر.
- SHA-256 للحزمة الداخلية: `f23d0663eff32322b12ce6a1ad8f8b17f1527a648965d8e18b3c0747c89f057a`.
- SHA-256 للأرشيف الخارجي وفق Artifact digest: `28f9c0d4754a24e4d5468b3310f1e9f1612e189815c203da79a4925174276df2`.

لا تخلط بين حجم/بصمة ZIP الخارجي وبين ZIP الداخلي المفحوص.

## 3. مراجعة النقاط المفتوحة — القرار ومعيار الإغلاق

| البند | الحالة بعد CI #882 | الأثر على التسليم الجامعي | ما يلزم قبل اعتباره مغلقاً |
|---|---|---|---|
| PC-control protocol/client/end-to-end | **مغلق رقمياً ضمن النطاق المختبر**: host framing/CRC/recovery، firmware، وPC→CPU→I²C sensor BFM regression اجتازت خطوات CI؛ سجل المشروع السابق يوثق 17/17 host tests | متطلب أساسي؛ لم يعد فجوة محاكاة بحسب أدلة هذا الرأس | إرفاق مواصفة البروتوكول ونتائج host tests وسجل end-to-end بالحزمة النهائية. لا تدّعِ USB-serial مادي |
| GNU RISC-V GCC bare-metal C | **مغلق رقمياً ضمن البرامج المختبرة**: بناء ELF وتشغيل C على RTL، مع أدلة I²C وUART ISR | متطلب أساسي؛ دليل مناسب للتسليم الرقمي | إرفاق ELF/MAP/disassembly/صور الذاكرة وسجلات المحاكاة، مع توضيح أن التنفيذ كان في RTL simulation |
| UART Machine ISR | **مغلق رقمياً ضمن الحالات المختبرة**: RX/TX_DONE/error ISR regression | يدعم متطلب UART والمقاطعات | احتفظ بأدلة ISR؛ لا تعمم إلى FIFO/DMA أو خصائص غير منفذة |
| تزامن external/I²C/UART IRQ | **مغلق للحالات المتزامنة المختبرة** في regression؛ لا يعني ذلك إثبات كل ترتيب/توقيت ممكن | مقبول ضمن نطاق المحاكاة المعلن | وثّق أن المصادر تندمج في خط IRQ واحد وأن ISR يحدد السبب ويمسح المصدر |
| external IRQ القصير | **مفتوح/غير مثبت**؛ العقد الحالي level-sensitive، والاختبارات تثبت مستويات معلقة/مستمرة لا التقاط pulse قصير | ليس مانعاً إذا كان العقد المعتمد يطلب مستوى يبقى فعالاً حتى الخدمة | اكتب شرط المصدر الخارجي بوضوح: يبقي IRQ فعالاً حتى الإقرار. إن كان مطلوباً التقاط نبضات، أضف latch/queue واختبارات مخصصة |
| async memory → Block RAM | **OPEN BLOCKER لمسار FPGA الذي يشترط BRAM**؛ قراءة الذاكرة الحالية غير متزامنة، وYosys generic check لا يثبت استنتاج BRAM | ليس مانعاً للتسليم الرقمي إذا كانت اللوحة اختيارية؛ مانع قبل ادعاء تنفيذ FPGA على BRAM | قرار معماري موثق: إبقاء logic memory أو تعديل عقد الذاكرة/الكمون ثم اختبار وإعادة CI وQuartus |
| `misa=0` واكتشاف قدرات المنصة | **مفتوح كعقد منصة/برمجيات**؛ لا يوجد حتى الآن descriptor موحد مثبت في هذه المراجعة | لا يمنع عرض برنامج bare-metal مبني على target ثابت إذا وثّق ذلك؛ لكنه يضعف قابلية اكتشاف المنصة برمجياً | توثيق سبب السياسة وآلية تعريف الذاكرة والملحقات والميزات للبرمجيات، ثم إضافة اختبار C/RTL للآلية المختارة |
| عقد Single-Cycle | **فجوة تحقق مستقلة**؛ توجد اختبارات وظيفية واسعة، لكن لا أعدّها بديلاً عن checker مستقل يثبت علاقة كل تعليمة/retirement بدورة التنفيذ وفق العقد | أولوية هندسية عالية قبل ادعاء تحقق زمني شامل؛ لا يوجد دليل أنها علة وظيفية حالية | أضف assertion/monitor يحدد دورة القبول/التقاعد، PC، غياب stalls، وسلوك trap/interrupt، ثم اختبر الحالات العادية والاستثنائية |
| Questa `vlog/vsim` | **نجح التشغيل المحلي للاختبارات الخمسة المحددة** على Questa 2025.2؛ ترجمة ومحاكاة I²C Master وInput Filter وIntegration وCore Smoke وFPGA Compact Demo، مع اكتمال `run_all.do`. ملفات WLF موجودة وغير فارغة لكن لم تُراجع موجاتها كلها يدوياً | يثبت بيئة Questa المحلية للاختبارات المذكورة، ولا يثبت تغطية كل التصميم أو سلامة كل الموجات | راجع تعديلات DO وRAM المحلية، ثم أعد تشغيل المجموعة على نسخة المصدر المتزامنة واحفظ/افتح WLF وفهرس الإشارات |
| Quartus Analysis & Synthesis/Fitter/TimeQuest | **لم يثبت التشغيل الفعلي**؛ فحوص QPF/QSF/SDC ساكنة وYosys generic synthesis ليست بديلاً | DE10-Lite والـFPGA المادي اختياريان/مشروطان بتوفر العتاد؛ لا يمنع التسليم الرقمي | عند اختيار مسار FPGA: تشغيل Quartus فعلياً وحفظ تقارير Analysis/Synthesis وFitter وTimeQuest ومراجعة warnings وslack |
| SDC external I/O delays | **مفتوح/غير محسوم** لمتطلبات UART/I²C الخارجية الفعلية | مشروط بمسار FPGA والواجهات الفيزيائية | تحديد الطرف المقابل، تأخيرات الإرسال/الاستقبال، clock relationship، والـboard/sensor datasheets قبل اعتماد قيود I/O |
| لوحة DE10-Lite والحساس وUSB-UART المادي | **غير منفذ/غير مثبت**؛ اختبار wrapper مع BFM محاكاة رقمية | ليس متطلب قبول أساسي حسب الاستمارة المعتمدة، وهو اختياري | لا تذكر hardware bring-up. إذا توفر العتاد، نفذ فحص الجهد والـpull-ups والـpins والساعة/reset ثم اختبارات فعلية موثقة |
| RISC-V ACT / full-core formal proof | **غير منفذ**؛ المتاح bounded simulation وDII/Sail subsets وCSA invariant محدود | ليس شرطاً تلقائياً للتسليم الجامعي ما لم يُطلب صراحة؛ يجب الإفصاح عن حدوده | لا تستخدم وصف “ISA certified” أو “fully formally verified”. وسّع التحقق فقط إذا طلب معيار القبول ذلك |
| فهرس الموجات | **جزئي**: أدلة VCD/FST وسجلات CI محفوظة؛ لا يعني ذلك مراجعة يدوية لكل موجة أو وجود Questa WLF | يلزم تنظيمه لتسهيل تقييم المشرف وإعادة الاختبار | فهرس يربط requirement→testbench→signals→waveform/log→CI run/SHA، مع تمييز VCD/FST عن WLF |

## 4. تدقيق نطاق المعمارية والادعاءات

1. ISA المعتمدة تبقى **54 مدخلاً**: 40 RV32I بما فيها FENCE + 8 RV32M + 6 Zicsr. MRET خارج العدد، وFENCE.I خارج النطاق. لا توسع العدد دون قرار ومراجعة للمصفوفة.
2. نجاح CI #882 لا ينقل نتائج الفرع تلقائياً إلى `main`، ولا يعني أن PR #17 قد دُمج.
3. اختبار DE10-Lite wrapper هو محاكاة رقمية مع BFM، وليس برمجة لوحة فعلية.
4. نجاح Yosys structural check لا يثبت Quartus fit أو Fmax أو timing closure.
5. نجاح CSA formal لا يثبت كامل Booth multiplier أو كامل RV32IM core.
6. Sail/DII يثبت تطابق traces محددة ضمن حدود المقارنة المنفذة، وليس شهادة ACT.
7. الحساس الافتراضي BFM لا يثبت بروتوكولاً كهربائياً مع حساس مادي.
8. لا يوجد في هذه المراجعة ما يبرر إعلان التصميم خالياً من الأخطاء أو مكتملاً بنسبة 100%.

## 5. تعارضات التوثيق التي يجب عدم تجاهلها

- README السابق كان يشير إلى CI #880 والرأس `405010...` بوصفهما الأحدث؛ هذه الإشارة أصبحت قديمة بعد CI #882.
- `docs/DEEP_AUDIT_2026-12-11.md` كان كذلك مربوطاً بـCI #880، لذا يجب تحديثه أو وسمه صراحة كتقرير تاريخي.
- `docs/IMPLEMENTATION_STATUS.md` و`docs/VERIFICATION_PLAN.md` يحتويان لقطات تاريخية/قديمة تصف PC-control وGCC وUART ISR كفجوات، رغم أن CI #882 يثبت تنفيذ اختبارات هذه المسارات. لا تستخدم هذه الفقرات القديمة كحالة حية.
- `docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md` يحفظ سجلّاً تاريخياً مهماً لكنه يحتاج ملحق حالة أحدث يربط المتطلبات بأدلة CI #882.
- هذه المراجعة لا تغير RTL ولا ISA ولا متطلبات الاستمارة؛ إنها تصنف الأدلة والقيود فقط.

## 6. قرار التسليم المقترح

**يمكن تجهيز تسليم جامعي للتصميم الرقمي والمحاكاة** بشرط أن يذكر التقرير النهائي بوضوح:
- أن RTL RV32IM + Zicsr ومحيط MMIO وواجهة PC-control وبرامج GCC C اجتازت الاختبارات الرقمية المحددة في CI #882.
- أن الحزمة المرفقة تطابق الرأس المحدد وتحتوي المصدر وأدلة CI مع manifest وSHA-256.
- أن Questa/Quartus الفعليين والـFPGA/الحساس المادي لم يثبت تشغيلها/اختبارها.
- أن BRAM mapping وplatform capability discovery وعقد Single-Cycle وفهرس الموجات تبقى أعمالاً هندسية مفتوحة أو مشروطة بحسب نطاق التقييم.
- أن formal وSail/DII نتائج محدودة لا ACT ولا full-core proof.

**لا تعتمد تسليم FPGA مادي أو تقرير timing/fit** قبل تشغيل الأدوات والعتاد فعلياً وجمع تقارير قابلة للمراجعة.

## 7. مراجع التشغيل

- CI #882: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48751086206
- الرأس المختبر: https://github.com/alguniedabdalluh-debug/-RISCV/commit/904f630c8fdaa55ebda44f9f7f9b28d1d7b75f19
- Artifact الحزمة: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48751086206/artifacts/16503712189
