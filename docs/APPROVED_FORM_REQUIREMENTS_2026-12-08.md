> **تحديث مرجعي أحدث — 9 ديسمبر 2026، CI #768:** استمارة التسجيل تنص صراحة على «واجهة تحكم PC للتواصل مع المستشعرات» إضافة إلى UART debugging/data transfer؛ لذلك PC-control متطلب أساسي. وجود UART MMIO أو نجاح UART ISR لا يثبت PC protocol/client/end-to-end. على رأس `f782fb7d3f1737bcd4a2551f41b5610437163af0` اجتاز CI #768 الوظائف السبع (run ID `48357850397`). انظر `docs/REPORT_CI768_AR.md` للحالة والدليل الأحدث. أي إشارة أدناه إلى CI #766 أو رؤوس أقدم هي سجل تاريخي وليست أحدث نقطة تحقق.

# المطابقة مع استمارة مشروع التخرج الرسمية — تحديث 8 ديسمبر 2026

> **تصحيح مرجعي — 9 ديسمبر 2026، CI #766:** النص الأصلي لاستمارة التسجيل يذكر ضمن المخرجات المطلوبة: «واجهة تحكم PC للتواصل مع المستشعرات، وواجهة UART لأغراض تصحيح الأخطاء (debugging) ونقل البيانات». لذلك واجهة تحكم PC **متطلب أساسي** وليست اختيارية؛ وجود UART لا يثبت وحده اكتمالها. المطلوب المتبقي هو تحديد بروتوكول/صياغة الرسائل والأوامر والاستجابات، وتنفيذ عميل PC أو host model رسمي، واختبار end-to-end. كذلك ثبتت بالفعل برامج GCC C bare-metal G1/G2/G3 وUART Machine ISR في CI #760/#763/#765 وأعيدت في CI #766؛ أي فقرة تاريخية أدناه تقول إن GCC أو UART ISR غير منفذ هي وصف لحالة سابقة وليست الحالة الحالية.
>
> **الحالة الحية عند هذا التحديث:** الفرع `audit/engineering-audit-2026-12-08`، HEAD `b246b493adbd95423d1c56f6987c233c6cf7c70e`، CI #766 run `48354218855` = 7/7 PASS. PR #17 Draft/Open/Not merged، وقاعدته `feature/mmio-i2c-controller`.
>

## 1. تعريف المشروع والمرجع الحاكم

العنوان المعتمد:

**Design and Simulation of a 32-bit RISC-V RV32IM Microcontroller with Hardware Interrupts and I²C Sensor Communication**

يُستخدم هذا المستند لتفسير متطلبات استمارة التسجيل التي زوّد بها الفريق، وليس لتوسيع النطاق بافتراضات غير مثبتة. المشروع المقصود هنا هو مشروع التخرج **RISC-V RV32IM ذي 32 بت** فقط. لا علاقة لهذا المستند بمعالج 16-bit ذي 14 تعليمة؛ ملفاته واختباراته ومصفوفاته مستقلة تماماً ولا يجوز دمج أدلتهما.

### قرار مهم بشأن FPGA

الفقرة الخاصة بالنموذج الأولي على Intel DE10-Lite وتوصيل حساس مادي تصفهما بأنهما **اختياريان ومشروطان بتوفر العتاد**. بناءً عليه:
- RTL القابل للتوليف والمحاكاة مطلب أساسي.
- لا يُشترط لنجاح المخرجات الأساسية توفر DE10-Lite أو حساس فعلي.
- Quartus Fitter وTimeQuest وملف SOF وبرمجة اللوحة وقياسات الحساس المادي هي مخرجات إضافية اختيارية، وليست بوابات قبول أساسية.
- لا يجوز الخلط بين نجاح Yosys generic structural check وبين نجاح Quartus fitting على FPGA محدد.

## 2. مصفوفة المتطلبات والأدلة الحالية

| # | المتطلب | التصنيف | الحالة المثبتة حتى رأس الفرع الحالي | الحكم الهندسي |
|---:|---|---|---|---|
| 1 | معالج/متحكم RISC-V بعرض 32 بت، RTL قابل للتوليف | أساسي | نواة SystemVerilog 32-bit وطبقة نظام demo موجودتان. فحوص Icarus وVerilator وYosys نجحت على الرأس الحالي | منفذ ومتحقق رقمياً ضمن أهداف الفحص؛ لا يعني ذلك إثبات ملاءمة كل FPGA |
| 2 | مجموعة RV32I الأساسية | أساسي | مصفوفة 40 تعليمة RV32I، تشمل FENCE وECALL وEBREAK، مع إضافة اختبار FENCE مستقل | فجوة FENCE السابقة أُغلقت في RTL واختبار CI #712؛ لا ندعي شهادة توافق رسمية شاملة |
| 3 | امتداد RV32M | أساسي ضمن RV32IM | العمليات الثماني MUL/MULH/MULHSU/MULHU/DIV/DIVU/REM/REMU موجودة ومختبرة | توجد تغطية directed وbounded/random ومرجعية؛ لا تعادل شهادة RISC-V رسمية |
| 4 | مقاطعات عتادية Machine-mode | أساسي | مسار CSR/Trap/MRET ومدخل external IRQ موجود؛ I²C DONE ISR وUART RX/TX_DONE/error Machine ISR مثبتة ببرامج GCC C، واختبار simultaneous external+I²C+UART RX ناجح | متحقق رقمياً ضمن سيناريوهات level-sensitive المختبرة؛ لا يدعي التقاط نبضات قصيرة أو إثبات FPGA مادي |
| 5 | I²C للتواصل مع الحساس | أساسي | وحدة I²C MMIO وتكامل CPU مع Sensor BFM يقرأ 0x5A من سجل افتراضي؛ يتضمن START/Repeated START/STOP وIRQ/ISR/W1C/MRET | مثبت بمحاكاة رقمية مع نموذج حساس؛ ليس اختبار حساس مادي |
| 6 | واجهة تحكم PC للتواصل مع المستشعرات | أساسي — منصوص عليها في الاستمارة | UART موجود ويمكن اعتماده كطبقة نقل بعد تحديد العقد؛ لا يوجد protocol/frame/command specification نهائي ولا PC client أو end-to-end request/response test | **متطلب أساسي مفتوح**؛ يجب اعتماد بروتوكول التحكم ثم تنفيذه واختباره من المضيف إلى CPU/MMIO/I²C sensor model والعودة |
| 7 | UART للتصحيح ونقل البيانات | أساسي | UART 8N1 TX/RX وMMIO وIRQ/W1C؛ CPU polling مثبت، وبرنامج GCC C UART Machine ISR يثبت RX وTX_DONE وأخطاء FRAME/OVERRUN/CONFIG/TX_OVERRUN؛ simultaneous IRQ regression ناجح | **متحقق رقمياً في CI #766** ضمن RTL simulation؛ لا يثبت بحد ذاته PC-control protocol أو اتصالاً مادياً |
| 8 | Testbenches وwaveforms للمعالج والمقاطعات والملحقات | أساسي | توجد regression suites واختبارات تكامل CPU/I²C/IRQ وUART unit، إضافة إلى VCD لاختبارات محددة وCI قابل للتكرار | تحقق واسع موجود؛ مطلوب استكمال فهرس موجات قبول نهائي وربط كل مطلب بملف waveform وأمر إعادة التشغيل |
| 9 | تطبيق C bare-metal مبني باستخدام RISC-V GCC لـRV32IM | أساسي | ثلاثة برامج freestanding C حقيقية G1/G2/G3 بنيت بـ `riscv64-unknown-elf-gcc` مع `-march=rv32im_zicsr -mabi=ilp32`، وأنتجت ELF/MAP/disassembly/IMEM/DMEM ثم شغلت على core RTL | **متحقق بالمحاكاة الرقمية**؛ G1/G2/G3 PASS في CI #760/#763/#765 وأعيدت في CI #766؛ لا يعني تشغيل FPGA فعلي |
| 10 | نموذج FPGA DE10-Lite وحساس فعلي | اختياري | لم يُثبت Quartus Fitter/TimeQuest أو SOF أو برمجة لوحة أو قياس حساس مادي. يوجد قيد محتمل متعلق بذاكرة async read موثق في ADR-002 | ليس شرط قبول أساسي. يعالج فقط إن توفرت اللوحة واختير مسار النموذج الاختياري |

## 3. أحدث نقطة تحقق قابلة للتتبع

- المستودع: https://github.com/alguniedabdalluh-debug/-RISCV
- فرع التدقيق: `audit/engineering-audit-2026-12-08`
- الرأس الحالي لفرع التدقيق: `15e3f5ac80d77656c32b2e558b37bb8effb00e1c`.
- GitHub Actions CI #728 على الرأس نفسه: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48003817654
- النتيجة: **7/7 jobs completed successfully**.
- سجل Icarus يثبت PASS لاختبار FENCE، وUART MMIO المستقل، وتكامل RV32 MMIO/I²C والحساس الافتراضي والمقاطعة، واختبار CPU-driven UART polling TX/RX (`0xA5` إرسالاً و`0x3C` استقبالاً).
- حارس المكتبة في التشغيل نفسه تحقق من 13 ملفاً مطلوباً، و54 مدخلاً ISA، و109 صفوف تحقق، وتطابق نسخ CSV وروابط README الداخلية.
- PR #17: https://github.com/alguniedabdalluh-debug/-RISCV/pull/17 — Draft / Open / Not merged. قاعدة PR هي `feature/mmio-i2c-controller` وليست `main`.

وظائف CI السبع: `yosys-structural-check`, `verilator-lint`, `dii-tandem-reference`, `fpga-demo-system`, `iverilog-simulation`, `formal-csa-invariant`, `sail-rvfi-dii-reference`.

## 4. ما الذي يعنيه نجاح الاختبارات وما الذي لا يعنيه؟

نجاح CI #728 يثبت نجاح الأهداف المحددة في وظائفه وعلى SHA المذكور فقط؛ ولا يحول الفحوص المحدودة إلى شهادة توافق رسمية. وهو لا يعني:
- شهادة RISC-V ISA/ACT رسمية أو توافقاً كاملاً لكل الحالات المعمارية.
- إثباتاً رسمياً كاملاً للنواة؛ formal-csa-invariant محدود بحفظ مجموع صفوف CSA في شجرة Booth.
- تشغيل Questa/ModelSim فعلياً؛ التحقق المعروف لملفات DO هو تحقق ساكن للملفات والمسارات.
- نجاح Quartus Fitter أو TimeQuest أو إنشاء SOF أو تشغيل لوحة فعلية.
- اكتمال PC-control protocol/client واختبار end-to-end؛ وجود UART MMIO أو نجاح GCC UART ISR لا يغلق واجهة التحكم PC.
- تشغيل UART/الحساس على عتاد مادي.
- اختبار حساس I²C مادي.

## 5. الفجوات الأساسية المتبقية

1. **PC control interface:** المتطلب منصوص عليه في الاستمارة؛ اعتماد بروتوكول التحكم مع المشرف/الفريق، وتحديد frame sync/length/command/response/error/timeout، ثم PC client أو host BFM واختبارات end-to-end إلى CPU/MMIO/I²C.
2. **Platform capability discovery:** تحديد آلية غير معيارية موثقة لاكتشاف RV32IM/Zicsr والذاكرة والملحقات مع بقاء `misa=0`، ثم RTL/software C tests.
3. **Waveform/evidence catalog:** توحيد أسماء VCD وأوامر التشغيل والإشارات الأساسية وCI run/SHA/artifact لكل regression.
4. **متانة النظام:** استكمال مراجعة reset وMMIO decode وfault semantics وحدود parameters وUART/I²C corner cases وpending IRQ بعد MRET. عقد external IRQ الحالي level-sensitive؛ لا توجد مطالبة بالتقاط نبضات قصيرة.
5. **FPGA اختياري:** Quartus/board فقط عند توفر العتاد؛ لا يعيق المخرجات الرقمية الأساسية.
6. **قرار FPGA اختياري:** إذا تقرر النموذج المادي، يجب معالجة توافق الذاكرة async-read مع ذاكرة FPGA المتزامنة واختيار device/pins/clock constraints قبل ادعاء نجاح fit.

## 6. سجل التغييرات التي يجب أن تبقى واضحة

- تمت إضافة FENCE إلى النواة واختبارها؛ أصبحت المصفوفة 54 تعليمة: 40 RV32I + 8 RV32M + 6 Zicsr. MRET تعليمة تحكم/عودة من المقاطعة موثقة خارج عدد 54. FENCE.I تظل خارج النطاق لأنها من Zifencei.
- تمت إضافة UART مستقلة وربطها في top ودمج خط IRQ. اختبار الوحدة ناجح، وأضيف اختبار CPU polling في CI #719 وما بعده؛ يرسل 0xA5 ويستقبل 0x3C مع IRQ_EN=0. هذا لا يثبت UART ISR أو PC protocol.
- CI #711 فشل سابقاً في اختبار UART عند minimum divider بعد أن ولّد frame malformed بايتاً وهمياً `0xFF`. تم إصلاح السبب بإضافة RX_RECOVER حتى يعود RX إلى idle فعلياً قبل إعادة التسليح. CI #712 أعاد التشغيل واجتاز الاختبارات؛ يجب الاحتفاظ بسجل الفشل التاريخي وعدم محوه.
- فشل/نجاح CI على فرع التدقيق لا ينتقل تلقائياً إلى `main`. لا يتم دمج PR #17 تلقائياً.

## 7. قاعدة فصل المشروعين

هذا المستودع والوثائق أعلاه خاصان بمشروع التخرج **RV32IM 32-bit**. يوجد لدى الفريق مشروع آخر مستقل لمعالج **16-bit يحتوي 14 تعليمة**؛ لا تنقل منه ISA أو RTL أو الصور أو الاختبارات أو تقارير المحاكاة إلى هذا المستودع، ولا تستخدم أدلته لإثبات متطلبات RISC-V.


## 8. آخر تحديث دقيق للرأس الحالي

في 8 ديسمبر 2026 اجتاز الرأس `15e3f5ac80d77656c32b2e558b37bb8effb00e1c` تشغيل GitHub Actions #728 بنتيجة 7/7. هذا الرأس ما زال ضمن PR #17 المفتوح Draft وغير المدمج، وقاعدة PR هي `feature/mmio-i2c-controller`. لا تنسب أدلة هذا الفرع إلى `main`.

## 8. تحديث مرجعي للرأس الحالي — 8 ديسمبر 2026

- رأس فرع التدقيق عند إعداد هذا التحديث: `3cf42d84b093030367c919267a8eaf9e541eb444`.
- أحدث تشغيل GitHub Actions ظاهر أثناء الفحص: #738، الحالة `in_progress`، للرأس `3cf42d84b093030367c919267a8eaf9e541eb444`؛ الرابط https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48008163955.
- آخر تشغيل مكتمل موثق بنتيجة 7/7 هو CI #735 على SHA `b885156d42ad8f397b3326707949beabf37e46b0`: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48007225836. هذه النتيجة تغطي الكود الوظيفي الذي لم يتغير في المقارنات اللاحقة؛ لكن لا تعلن نجاح تشغيل الرأس الأحدث ما دام قيد التنفيذ.
- المصفوفة الحالية 54 بنداً: 40 RV32I تشمل FENCE، و8 RV32M، و6 Zicsr؛ MRET خارج العدد وFENCE.I خارج النطاق.
- الحالة المفتوحة حالياً: PC-control protocol/client/end-to-end، platform capability discovery، واستكمال waveform catalog ومراجعة المتانة. UART Machine ISR وGCC G1/G2/G3 وتزامن المصادر level-sensitive مثبتة في CI #766.
- DE10-Lite والحساس الفعلي اختياريان ومشروطان بتوفر العتاد حسب الاستمارة؛ لا توجد نتيجة Quartus Fitter/TimeQuest أو SOF أو برمجة لوحة أو اختبار حساس مادي. كما لم يتم تشغيل Questa فعلياً؛ الموجود فحص ساكن لملفات DO.
- PR #17 ما زال Draft/Open وغير مدمج، وقاعدته `feature/mmio-i2c-controller`، وليس `main`. لم تُجرَ أي كتابة على `main` ضمن هذا التحديث.


## أحدث تحديث لرأس الفرع — 8 ديسمبر 2026، CI #741

- رأس فرع التدقيق الحالي: `b6c854d1814ca5eb5656cff1c74ec10380f51942`.
- اجتاز GitHub Actions [CI #741 بنتيجة 7/7](`https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48009461881`) على الرأس نفسه.
- أُضيف `rtl/uart_mmio.sv` و`firmware/i2c_mmio_demo.hex` إلى `quartus_simulation/quartus/RISCV_I2C_Demo.qsf` لأن top-level `rv32_mmio_i2c_demo_top` يستدعي وحدة UART ويستخدم صورة I²C firmware.
- المشروع الجذري `RISCV_FPGA_Demo.qpf/.qsf` يستهدف `rv32_fpga_demo_top` (ذاكرة ROM/RAM وLED). المشروع المتداخل `quartus_simulation/quartus/RISCV_I2C_Demo.qpf/.qsf` يستهدف `rv32_mmio_i2c_demo_top` (CPU + I²C + UART).
- كلا المشروعين لا يحددان DEVICE أو أرجل PIN أو I/O standards أو SDC. لم يُشغّل Quartus Fitter/TimeQuest أو تُولّد SOF أو تُبرمج لوحة فعلية. النموذج الفيزيائي اختياري ومشروط بتوفر العتاد حسب الاستمارة.


## PC-control interface decision and current implementation state

The team has selected USB-to-UART as the PC transport. The PC sends framed commands; the RV32IM firmware validates them and performs sensor access through the existing I2C MMIO controller. The processor remains the sole I2C bus master. Protocol v1 and the command allow-list are defined in `docs/PC_CONTROL_PROTOCOL_V1.md`.

At this commit, the protocol specification, host client, bare-metal C firmware, image checker, and end-to-end Icarus regression are being added to CI. The requirement remains **in progress** until the exact-head run proves host tests, GNU RISC-V GCC build, and the CPU/UART/I2C/sensor BFM round trip. USB-serial hardware and a physical sensor are not claimed tested.
