# الملخص الهندسي الشامل ونقطة استئناف العمل — مشروع التخرج RISC-V RV32IM
**التاريخ:** 8 ديسمبر 2026 | **الفرع:** `audit/engineering-audit-2026-12-08`  
**آخر رأس اجتاز CI كاملاً:** `b885156d42ad8f397b3326707949beabf37e46b0` — CI #735، 7/7 PASS.  
**آخر تغيير RTL وظيفي:** `b7553ae2921cbff50ad063b47a86a230ec1375f3` (سياسة fetch-fault-over-MEI)؛ وإصلاح توقيت testbench في `15e3f5ac80d77656c32b2e558b37bb8effb00e1c`.  
**PR #17:** Draft/Open/Not merged؛ base `feature/mmio-i2c-controller` وليس `main`.

> **تحديث حاكم — 8 ديسمبر 2026، CI #735:** رأس فرع التدقيق `b885156d42ad8f397b3326707949beabf37e46b0` اجتاز GitHub Actions [run #735 بنتيجة 7/7](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48007225836). PR #17 ما زال Draft/Open/Not merged وقاعدته `feature/mmio-i2c-controller`؛ لم يتم الدمج إلى `main`. حارس المكتبة اجتاز 13 ملفاً، و54 مدخلاً ISA (40 RV32I تشمل FENCE + 8 RV32M + 6 Zicsr)، و109 صفوف تحقق، مع تطابق CSV. اجتاز اختبار `tb_trap_csr.sv` أولوية fetch-fault-over-MEI؛ وأظهر retirement monitor عدد 264 حدثاً (239 retired و25 traps). اختبار CPU↔UART polling ناجح: TX=0xA5 وRX=0x3C وDATA read-to-clear وRAM PASS marker؛ IRQ_EN=0، ولذلك لا يثبت UART ISR.
>
> **المتبقي الأساسي:** UART Machine-mode ISR وتزامن مصادر المقاطعة، اعتماد معنى وبروتوكول واجهة PC مع المشرف ثم تنفيذ PC client، تطبيق C bare-metal حقيقي مبني بواسطة RISC-V GCC، وفهرس موجات قبول نهائي. DE10-Lite والحساس المادي مسار اختياري ومشروط بالعتاد. لا يوجد حتى الآن إثبات Quartus Fitter/TimeQuest/SOF أو اختبار لوحة أو حساس فعلي أو تشغيل Questa الفعلي أو شهادة ACT.

> هذا المستند يخص مشروع التخرج RV32IM ذي 32 بت فقط. يوجد مشروع منفصل لمعالج 16-bit و14 تعليمة؛ يمنع خلط مواصفاته أو ملفاته أو اختباراته أو أدلته مع هذا المشروع.

## 1. تعريف المشروع والنطاق
العنوان الرسمي: **Design and Simulation of a 32-bit RISC-V RV32IM Microcontroller with Hardware Interrupts and I²C Sensor Communication**.

المطلوب الأساسي: RTL قابل للتوليف لمعالج RV32IM بعرض 32 بت، مقاطعات عتادية، واجهة PC للتحكم، UART للتصحيح/نقل البيانات، واتصال I²C بحساس. الإثبات يتضمن testbenches ومحاكاة وموجات للمعالج والمقاطعات والملحقات، وبرامج bare-metal C مترجمة باستخدام RISC-V GCC لمعمارية RV32IM. DE10-Lite والنموذج المادي للحساس اختياريان/مشروطان بتوفر العتاد؛ لا تجعل Fitter أو TimeQuest أو SOF أو اللوحة أو الحساس المادي شرط قبول أساسي. قابلية RTL للتوليف مطلوبة.

## 2. فصل المشروعين
- مشروع التخرج: RV32IM، 32-bit، ISA matrix ذات 54 مدخلاً، SystemVerilog، I²C وUART وMachine CSR/interrupts.
- المشروع الآخر: CPU بعرض 16 بت و14 تعليمة. لا تستخدم أي مصدر أو كود أو testbench أو نتيجة منه لإثبات مشروع RISC-V.
- الأرقام القديمة 53/39 قد تكون snapshots قبل إدراج FENCE؛ يجب وصفها كتاريخية وربطها بوقت وSHA.

## 3. المستودع والحالة
المستودع `alguniedabdalluh-debug/-RISCV`. فرع التدقيق `audit/engineering-audit-2026-12-08`. PR #17 مفتوح Draft وغير مدمج، وقاعدته `feature/mmio-i2c-controller` وليس `main`. لا تدمج دون طلب صريح.

CI #716، run ID `47989439066`, على SHA `6b0b7681a8aaaa1875fadf616100797636ef4529` مكتمل 7/7:
1. yosys-structural-check
2. verilator-lint
3. dii-tandem-reference
4. fpga-demo-system
5. iverilog-simulation
6. formal-csa-invariant
7. sail-rvfi-dii-reference

الرابط: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47989439066

CI #716 أعاد اختبار RTL دون تغييره عن commit إصلاح UART RX. CI #714 ناجح أيضاً، لكن #716 أحدث checkpoint. لا تنسب هذه النتائج إلى main.

## 4. ISA الحالي
المصفوفة الحالية **54 مدخلاً فريداً**:
- 40 RV32I وتشمل FENCE.
- 8 RV32M.
- 6 Zicsr.
- MRET تعليمة Machine إضافية خارج عدّ المصفوفة وفق هذا التصنيف.
- FENCE.I غير مدعومة لأنها من Zifencei.

أضيفت FENCE كـ conservative global ordering point لأن التنفيذ single-cycle وin-order ولا توجد cache/store buffer/outstanding requests/reorder queue. `tb/tb_fence.sv` يغطي SW/FENCE/LW، FENCE.TSO، reserved fm/pred/succ، تجاهل rs1/rd، عدم الآثار الجانبية، وFENCE.I illegal/trap. سجل Icarus يثبت PASS FENCE. لا تدّع شهادة RISC-V رسمية أو formal proof شاملاً للنواة.

## 5. البنية العامة
النواة SystemVerilog أحادية الدورة Single-Cycle. أهم ملفات RTL:
- `rtl/rv32im_zicsr_singlecycle_core.sv`: النواة والتنفيذ والتحكم وCSR/Machine interrupt.
- `rtl/rv32_mmio_i2c_demo_top.sv`: ربط النواة والذاكرة وI²C وUART ومصادر IRQ.
- `rtl/uart_mmio.sv`: UART مستقل MMIO.
- I²C master/MMIO وtestbench sensor model حسب شجرة RTL الحالية.
- وحدات decode/ALU/muldiv/CSR حسب التقسيم الموجود.

تحقق Yosys hierarchy/check، Verilator strict lint، Icarus simulation نجح في CI #716. هذا لا يساوي timing closure أو FPGA fit أو تشغيل لوحة فعلية. افحص المصدر الحالي قبل افتراض widths/parameters/memory map.

## 6. I²C وMMIO والمقاطعات
I²C MMIO في المجال `0x40000000..0x40000020` وفق وثائق المشروع. top يجمع I²C IRQ مع مصادر IRQ الأخرى ويربطها بدخل النواة. تكامل CPU/MMIO/I²C مع نموذج حساس واختبارات interrupt/ISR/W1C/MRET ناجح في CI. هذا دليل simulation فقط، وليس قراءة حساس مادي.

يجب التفريق بين I²C unit test وCPU integration test وsensor model وبين physical sensor. كما يجب فحص CSR/trap/priority/mie/mstatus من RTL قبل ادعاء دعم كل أنواع وأولويات المقاطعات.

## 7. UART MMIO
الملفات: `rtl/uart_mmio.sv` و`tb/tb_uart_mmio.sv`، مع نسخ داخل مكتبة المشروع. الخصائص:
- 8N1، TX/RX، LSB-first.
- RX read-to-clear عند قراءة DATA.
- overrun وframing error، glitch rejection.
- رفض TX write أثناء busy.
- BAUD validation، IRQ enable/status، sticky W1C.
- لا FIFO (RX buffer byte واحد)، لا DMA أو flow control أو parity أو variable stop bits.
- لا يوجد physical PC/cable test.

Base = `0x40000100`:
| Offset | Register |
|---|---|
| +0x00 | DATA: write TX byte؛ read RX byte ويمسح RX_VALID |
| +0x04 | STATUS: [0] TX_BUSY، [1] TX_READY، [2] RX_VALID، [3] RX_OVERRUN، [4] FRAME_ERR، [5] TX_DONE، [6] CONFIG_ERR، [7] TX_OVERRUN |
| +0x08 | BAUD_DIV: cycles/bit، المجال 8..65535 |
| +0x0C | CTRL: bit0 TX enable، bit1 RX enable |
| +0x10 | IRQ_EN: bit0 RX، bit1 TX_DONE، bit2 errors |
| +0x14 | IRQ_STATUS: bit0 live RX_VALID، bits1..5 sticky W1C |

CLK_HZ الافتراضي 50MHz وBAUD_RATE الافتراضي 115200، divider يقارب 434. اختيار upper byte lanes [31:16] مع بيانات غير صفرية يرفع CONFIG_ERR. راجع RTL قبل تعديل semantics.

### عطل UART وإصلاحه
CI #711 كشف عيباً حقيقياً: بعد framing error عاد RX إلى RX_IDLE بينما RX pin ما زال low، فالتقط بقية الإطار التالف كإطار جديد phantom byte (ظهر 0xFF في min-divider test). أصلح commit `285795d3...` ذلك بإضافة RX_RECOVER state ينتظر رجوع RX المتزامن high قبل إعادة كشف start bit. أضيف اختبار يمنع RX_VALID phantom ويغطي min divider. CI #712 نجح بعد الإصلاح، ثم CI #716 أعاد نجاح suite. لا تخفِ #711؛ سجل السبب والإصلاح والاختبار اللاحق.

### مستوى دمج UART
UART unit test وMMIO decode/top wiring وIRQ composition موجودة وناجحة. top test يتحقق من TX idle-high وعدم تأثير UART على سيناريو I²C. لكن لم يثبت بعد CPU firmware فعلي يستقبل byte عبر UART ثم يعيده؛ لا يوجد CPU polling round-trip أو CPU UART ISR end-to-end. لا تصف UART/PC interface بأنها مكتملة.

## 8. أدلة التحقق
CI #716 يثبت نجاح الوظائف السبع المذكورة، ويشمل:
- FENCE directed test PASS.
- UART MMIO unit test PASS.
- CPU/MMIO/I²C integration PASS.
- Verilator lint.
- Yosys structural checks.
- DII tandem reference وSail RVFI-DII reference.
- Formal CSA invariant فقط (ليس formal proof كاملاً للـCPU).
- FPGA demo CI job (لا يعني bitstream أو board bring-up).

لا تكتب "المعالج مثبت رسمياً بالكامل" أو "100% complete". PASS يجب أن يقترن باختبار وسجل وSHA محدد.

## 9. تاريخ فشل CI وتصحيحه
- #711: فشل UART RX min-divider بسبب phantom byte بعد framing error؛ عولج بـRX_RECOVER.
- #712: 7/7 بعد إصلاح RTL.
- #714: 7/7، حارس المكتبة تحقق من 13 ملفاً و54 تعليمة و108 صفوف.
- #715: فشل قبل تشغيل RTL بسبب CSV field به commas غير مقتبسة؛ ليس RTL failure.
- أصلح CSV بإعادة parsing/serialization مع quoting صحيح والتحقق من أن كل صف بيانات 10 أعمدة، ونسختا CSV متطابقتان.
- #716: 7/7 على SHA الحالي، وحارس المكتبة 13 ملفاً و54 تعليمة و108 صفوف وروابط README سليمة.

مصفوفة التحقق 108 صفوف بيانات + header، 10 أعمدة. عند تعديل CSV استخدم parser/writer ولا تدرج commas دون quoting. حافظ على تطابق:
- `docs/VALIDATION_TEST_MATRIX.csv`
- `مشروع RISC/مصفوفة_التحقق.csv`

## 10. الفجوات الحالية — لا تدّع اكتمالها
1. CPU UART polling round-trip: CPU يضبط CTRL/BAUD، يستقبل byte من Host BFM، يقرأ DATA، يعيد إرساله TX، والـBFM يتحقق من القيمة والتوقيت والstatus.
2. CPU UART interrupt: تفعيل mie/mstatus، RX IRQ، trap handler يقرأ DATA ويخزنها، ثم MRET؛ يحتاج TB ودليل PASS.
3. PC host protocol/client: غير موجود كواجهة مكتملة معتمدة. أي framing proposal (sync/version/command/address/register/length/payload/CRC16) يجب وسمه مقترحاً pending supervisor approval.
4. Bare-metal C/GCC: لا يوجد دليل بناء وتشغيل C فعلي بـRISC-V GCC. يلزم toolchain، startup assembly، linker script، C firmware، disassembly وفحص عدم توليد تعليمات غير مدعومة، ثم محاكاة binary.
5. Memory/linker map: افحص top الحالي؛ أرقام IMEM 128 words/512B وDMEM 64 words/256B ظهرت سابقاً ويجب التحقق منها قبل اعتمادها. instruction/data address spaces قد تكون منفصلة. قد يلزم توسيع ROM لبرامج C.
6. لا اختبار PC serial cable فعلي.
7. لا Fitter/TimeQuest/SOF/board bring-up مثبت؛ FPGA hardware مشروط وليس بوابة أساسية وفق تفسير الاستمارة.
8. لا اختبار حساس I²C مادي مثبت.
9. مصطلح PC control interface في الاستمارة يحتاج تفسيراً/اعتماداً من المشرف.

## 11. خطة التنفيذ ذات الأولوية
### A. CPU-UART polling test
افحص core/top وROM init وMMIO decode. أنشئ برنامجاً صغيراً بترميز تعليمات موثوق أو assembler subset. Host BFM يرسل byte إلى uart_rx، CPU ينتظر RX_VALID ويقرأ DATA ويكتب DATA، والـBFM يفك TX ويتحقق من البايت. افصل الاختبار عن I²C test.
### B. UART IRQ ISR
بعد نجاح polling، أضف machine trap handler يقرأ DATA ويخزن القيمة، ثم MRET، واختبر pending/enable/clear.
### C. RISC-V GCC
تحقق من toolchain؛ جرّب `-march=rv32im_zicsr -mabi=ilp32 -ffreestanding -nostdlib` بما يلائم toolchain. أنشئ startup وlinker script بناءً على memory map الحقيقية. ابدأ firmware صغيراً، ثم C يتعامل مع UART/I²C. افحص ELF/objdump وشغّله بالمحاكي.
### D. PC host
اعتمد protocol مع المشرف، ثم host script (مثلاً Python/pyserial) واختبارات round-trip/timeout/error/CRC حسب المواصفات المعتمدة.
### E. التوثيق
لكل اختبار سجّل source/TB/command/tool version/log/SHA. حدّث مصفوفة التحقق ونسخ المكتبة معاً.

## 12. ملفات مرجعية
`docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md`، `docs/IMPLEMENTATION_STATUS.md`، `docs/ISA_BASELINE.md`، `docs/PROJECT_HANDOFF_2026-12-08.md`، `docs/SOURCE_AND_VERIFICATION_STATUS.md`، `docs/VALIDATION_TEST_MATRIX.csv`، `docs/UART_MMIO_INTERFACE.md`، `مشروع RISC/README.md`، `مشروع RISC/09_I2C_MMIO_والتكامل_والحدود.md`، `مشروع RISC/10_UART_MMIO_والتحقق.md`.

## 13. تعليمات المحادثة الجديدة
ابدأ بإعادة فحص branch head وPR #17 وCI #735 لأن المستودع قد يتغير. افتح الملفات الحالية قبل أي تعديل. لا تخلط مشروع 16-bit. لا تغيّر RTL لمجرد تحديث الوثائق. الخطوة التالية هي CPU-UART polling round-trip ثم UART ISR ثم bare-metal GCC. لا تعلن اكتمال أي متطلب قبل evidence واضح.

**قاعدة الدقة:** ميّز بين implemented وunit-tested وintegrated-tested وformally-proven وphysically-validated. وجود RTL لا يعني نجاح اختباره، ونجاح وحدة لا يعني اكتمال تكامل البرنامج أو الاتصال المادي.


## Exact-head refresh — 8 December 2026, CI #741

The current audit branch head `b6c854d1814ca5eb5656cff1c74ec10380f51942` passed all seven GitHub Actions jobs in [CI #741](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48009461881). The Quartus project-file correction added the UART RTL source and the I²C demonstration firmware HEX asset to the nested I²C integration project. No RTL or testbench files were changed by this correction.

Two board-neutral Quartus projects exist: the root project selects `rv32_fpga_demo_top`; the nested I²C project selects `rv32_mmio_i2c_demo_top`. Neither project has a selected FPGA device, pin map, I/O standards or SDC clock constraints. No Quartus Analysis & Synthesis/Fitter/TimeQuest/SOF or physical board test is claimed. Actual Questa execution is also not evidenced; CI checks DO-script paths statically only.
