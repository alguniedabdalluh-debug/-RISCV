> **وثيقة تأسيسية تاريخية — 1 ديسمبر 2026.** هذا التقرير يصف ما كان معروفاً قبل اكتمال RTL والتحقق اللاحق؛ لا يمثل الحالة الحالية ولا يجوز استخدام أرقامه/فجواته كحكم حالي. على سبيل المثال، النص القديم يفترض 53 تعليمة وغياب FENCE ويذكر أن المحاكاة لم تُشغل في ذلك الوقت. منذ ذلك الحين أضيفت FENCE وأصبحت المصفوفة 54 مدخلاً، وأضيف I²C وUART مع اختبارات CI فعلية. أحدث حالة: `docs/IMPLEMENTATION_STATUS.md`، `docs/ISA_BASELINE.md`، `docs/PROJECT_HANDOFF_2026-12-08.md`، CI #712 7/7 على SHA `285795d3a08d552b491615224ece41e24faffa61`. لا تزال واجهة PC، CPU-UART software test، وC/GCC مفتوحة. احتُفظ بهذا التقرير لأغراض تتبع نشأة القرارات فقط.

# تقرير التدقيق الشامل لمكتبة مشروع التخرج

**تاريخ المراجعة:** 1 ديسمبر 2026  
**حالة الوثيقة:** تقرير تدقيق وتحليل، وليس إعلان اكتمال RTL أو نجاح محاكاة فعلية.

## 1. ملخص تنفيذي وقرارات النطاق

تمت مراجعة الأرشيف الجديد `كتب ومراجع واكواد ومعامل وكل شي.zip` مع حزم التصميم والمواد الأصلية وسياق المشروع. القرار المعتمد بناءً على آخر توجيه من الطالب:

- المنتج الأساسي: **معالج RISC-V RV32IM + Zicsr، أحادي الدورة Single-Cycle، بعدد 53 تعليمة محددة بالاسم في مصفوفة التعليمات**.
- 39 تعليمة مختارة من RV32I (باستثناء FENCE) + 8 RV32M + 6 Zicsr = 53.
- `MRET` تعليمة privileged إضافية خارج العدد 53، لازمة لمسار العودة من Machine trap إذا بقيت المقاطعات والاستثناءات ضمن المتطلبات.
- Multi-Cycle: للمقارنة والدراسة فقط. الأرشيف `RV32IM_Student_Integrated_Core_v1` هو نموذج متعدد الدورات قديم، وليس النواة النهائية.
- Pipelined: تحسين اختياري بعد قبول النسخة أحادية الدورة واكتمال التحقق، إذا بقي وقت كافٍ. لا يختلط بالنواة الأساسية ولا يؤخر إنجازها.
- **لا توجد لوحة تطوير مختارة حالياً.** لا نعتمد DE10-Lite أو MAX 10 أو DE0-CV أو RED-V أو أي pinout أو ذاكرة فيزيائية كمتطلب حالي. اختيار المنصة مؤجل إلى ما بعد نجاح تصميم النواة ومحاكاتها.
- بيئة العمل الأساسية للـRTL: SystemVerilog، وQuartus للتحليل/التركيب، وQuesta/ModelSim للمحاكاة. GHDL لا يدخل في خط المحاكاة الأساسي ما دام RTL النهائي SystemVerilog فقط.

**لا يمكن ضمان خلو التصميم 100% من كل الأخطاء قبل وجود RTL النهائي وتشغيل أدوات المحاكاة والتحليل عليه.** هذا التدقيق يحدد الحالة والعيوب والمخاطر وخطة إثباتها؛ لا يدّعي نتائج لم تُنفّذ.

## 2. منهج التدقيق وحدوده

1. التحقق من سلامة ZIP الرئيسي وقراءة قائمته الداخلية وفك الأرشيفين الداخليين.
2. جرد 192 إدخالاً داخل الأرشيف، وتصنيفها بحسب الامتداد والغرض.
3. فهرسة ملفات PDF واستخراج نصوصها صفحةً بصفحة متى أمكن، مع حصر الصور والصفحات ذات النص القليل.
4. مراجعة بصرية لمجموعات المحاضرات المحورية ذات الرسومات الكثيفة: Harris Ch.7 (162 صفحة)، Lec08 Single-Cycle (42 صفحة في نسخة الملف)، Lec12 Pipeline (24 صفحة)، Lec13 Pipeline Control (20 صفحة)، ومختبرات Single/Multi-Cycle، إضافة إلى صور مراجع التعليمات.
5. فحص ملفات SystemVerilog/VHDL، واستخراج أسماء الوحدات/الكيانات لتحديد التكرارات وخطر تجميعها في مشروع واحد.
6. مراجعة ملفات التعليمات والاختبارات ومواد مشروع الطلاب وملفات FSM/المعادلات وربطها بالنطاق المعتمد.
7. مقارنة الادعاءات المعمارية بمواصفات RISC-V الرسمية والتمييز بين المرجع الرسمي والمثال التعليمي.

**مهم:** لا يعني استخراج النص الآلي أن كل صورة صغيرة أو كل جزء من مخطط ممسوح أصبح مقروءاً بدقة؛ تم تمييز المواد المصورة أو ضعيفة OCR/النص صراحةً. كما أن عدم توفر Quartus/Questa في بيئة الفحص يعني أن RTL لم يُشغّل هنا عبر تلك الأدوات.

## 3. جرد الأرشيف الجديد بالأرقام

- الحجم المضغوط: نحو 80.3 MB.
- نتيجة اختبار سلامة ZIP الخارجي: لا يوجد عنصر تالف (CRC check passed).
- 192 إدخالاً في الفهرس، منها أرشيفان داخليان: `مراجع مهمة.zip` و`hiiirs.zip`.
- أنواع الملفات: 68 PDF، و56 SystemVerilog (`.sv`)، و46 VHDL (`.vhd`)، وملف VHDL واحد (`.vhdl`)، و4 ملفات Assembly (`.s`)، وملفات C/headers وبيانات وTest Vector وExcel وQSF ونصوص.
- مجموع صفحات ملفات PDF داخل الأرشيف بحسب خصائص الملفات: 4,066 صفحة عبر 68 نسخة. توجد نسخ مكررة؛ عدد بصمات PDF الفريدة 64.
- التكرارات الملحوظة تشمل: Harris Chapter 9، وثيقة privileged ثلاث نسخ، unprivileged نسختين. كما تكرر `riscvsingle.sv` وملفات برنامج الاختبار `riscvtest.s` و`riscvtest.txt` بين مواقع تعليمية.
- سجل كل 192 مدخلاً ومساره وحجمه وبصمته وتصنيفه محفوظ في `SOURCE_REGISTER_192_FILES.csv`.

## 4. تقسيم المصادر حسب القيمة للمشروع

### 4.1 مراجع حاكمة (Normative)

1. `riscv-unprivileged.pdf`: المرجع الأساسي لتنسيقات التعليمات وسلوك RV32I وM وZicsr. يجب تثبيت نسخة مصدّقة محددة في المشروع، وتسجيل رقم الإصدار وتاريخه. لا تُستنتج semantics من كتاب أو بطاقة مختصرة إذا خالفت المواصفة.
2. `riscv-privileged.pdf`: المرجع لسجلات CSR ذات الامتيازات، Machine traps/interrupts، `MRET`، `mstatus`, `mie`, `mip`, `mtvec`, `mepc`, `mcause`.
3. وثيقة NXP `UM10204.pdf`: مرجع لاحق لبروتوكول I²C، ولا تدخل في نواة CPU الأساسية.

**القرار:** المواصفات الرسمية تحكم السلوك؛ الكتب والمحاضرات تشرح طريقة التفكير، لا تحل محل المواصفة.

### 4.2 أفضل مرجع معماري للتنفيذ

`DDCArv_Ch7_Harris.pdf` (162 صفحة في نسخة الشرائح): يغطي microarchitecture، تحليل الأداء، datapath/control، Single-Cycle، Multi-Cycle، Pipeline، hazards وبعض المعماريات المتقدمة.

أبرز نقاطه التعليمية:
- صفحات 4–8: الفرق بين نماذج التنفيذ ومجموعة تعليمات مثال.
- صفحات 9–48 تقريباً: Single-Cycle؛ يبدأ بشرح `LW`، ثم بناء المسار، التحكم، المسار الحرج وزمن الدورة.
- صفحات 49–100 تقريباً: Multi-Cycle وFSM ومشاركة الموارد وحساب CPI.
- صفحات 101–135 تقريباً: Pipeline ومراحل IF/ID/EX/MEM/WB ومخاطر البيانات والتحكم والـforwarding/stall/flush.
- صفحات 136 وما بعدها: موضوعات متقدمة كـbranch prediction وsuperscalar/out-of-order؛ للمعرفة العامة وليست جزءاً من النسخة الأساسية.

`Lec08-singlecycle.pdf`: محاضرة معمقة تشرح منهج تصميم datapath بدءاً من ISA/RTL، وتبدأ بمسار `LW`، ثم RF، immediate، ALU، memory، writeback، branch/jump. أمثلتها تعليمية على subset، ويجب توسيعها إلى تعليماتنا الـ53.

`Lab13_Single-Cycle.pdf`: مختبر عملي مع ملفات SystemVerilog؛ عنوان الملف Lab13 بينما عنوان بعض صفحات التعليمات قد يسميه Lab 11. يحتوي توسيعاً محدوداً (مثل LUI/XOR) في السياق التعليمي. مفيد لفهم تسلسل التنفيذ من التصميم إلى المحاكاة، لا كمنتج نهائي.

### 4.3 مصادر مفيدة لمرحلة البرمجيات والأنظمة

- `DDCArv_AppB_Harris.pdf`: مرجع ملخص لمجموعة RISC-V والتعليمات والحقول؛ يستخدم لفهم سريع ومراجعة، لا لتحديد قائمة المشروع وحده.
- `DDCArv_Ch9_Harris.pdf`: Embedded I/O وMemory-Mapped I/O؛ يؤجل إلى مرحلة النظام المحيطي بعد قبول CPU.
- `DDCArv_AppC.pdf` ومواد C والـAssembly/Lab10–Lab12: مفيدة لاحقاً لإنشاء البرامج والاختبارات، وتحويل assembly إلى صور ذاكرة.
- `ahblite.sv` و`ahblite_abbreviated.sv` و`hdl_example_e9.1.sv`: أمثلة AHB-Lite مع RAM/ROM/GPIO/timer؛ مراجع لفهم bus/MMIO لاحقاً، وليست CPU ولا ينبغي دمجها الآن.

### 4.4 مصادر عربية تأسيسية

ملفات `1-معمارية.pdf`، ومواد `CPU`, `CPU Structure`, `control unit`, `branching`, `execution of complete instructions`, `pipelining` مفيدة للمفاهيم الأساسية بالعربية.

ملفات RAM organization/Design وmemory devices تساعد على فهم decoder/cells/organization/access time. أما ملفات cache/paging/TLB/segmentation/virtual memory فهي موضوعات صحيحة تعليمياً لكنها ليست من نطاق النسخة الأساسية (لا Cache ولا MMU ولا Virtual Memory في baseline).

بعض شرائح المحاضرات العربية تحتوي أخطاء تنضيد/ترميز أو تبسيطاً زائداً. إذا ظهر تضارب مع RISC-V ISA أو مرجع متخصص، تُقدّم المواصفة الرسمية.

### 4.5 مواد مقارنة لا تصلح للتنفيذ المباشر

- `Lab14_MulticycleControl.pdf`, `Lab15_Multicycle.pdf`, وملف FSM `divideby3FSM` أمثلة Multi-Cycle/تتابعية.
- ملفات `KML.rtf`, `معادلة التحكم.docx`, `الميكرو...Plan.pdf` وورقة “instruction micro-operations” من الطلاب مبنية على T1/T2/T3/T4 وحالات fetch/decode/execute/memory/writeback، وتحتوي DIV_WAIT/أعلام start/done؛ هذه تصف متعدد الدورات.
- صورة مخطط الطلاب ذات FSM وIR/A/B/ALUOut/MDR هي رسم متعدد الدورات. لا تنقل هذه السجلات كـinterstage micro-operation registers إلى Single-Cycle.
- `de0_cv.qsf` إعداد pinout للوحة DE0-CV، وBOM خاص بمختبر RED-V/مكونات خارجية؛ لا يمثلان لوحة المشروع ولا يحددانها.

## 5. تدقيق كود Harris أحادي الدورة

`riscvsingle.sv` ونسخة VHDL المقابلة نموذج تعليمي من كتاب Harris & Harris. يفيد في دراسة:
- وحدة `riscvsingle`, `controller`, `maindec`, `aludec`, `datapath`.
- PC وPC+4 وPCTarget، RF بقراءتين وكتابة، immediate extension، ALU، mux writeback.
- فصل IMEM عن DMEM؛ قراءة الذاكرة تجميعية في النموذج، والكتابة عند الحافة.
- نموذج `x0` ثابت صفراً.

لكن تعليق الملف نفسه يحصره في subset صغير: `lw, sw, add, sub, and, or, slt, addi, andi, ori, slti, beq, jal`، ويصرح بعدم تنفيذ Exceptions/Traps/Interrupts. لا يحتوي M أو Zicsr أو CSR أو MRET أو كامل branch/load/store/U/JALR. كما أن الـdecoder يستخدم X للـdefault/غير المدعوم في نموذج تعليمي؛ هذا لا يناسب تصميم مشروع يحتاج illegal-instruction behavior محدداً ونتائج حتمية.

**الحكم:** لا ننسخ التصميم باعتباره core نهائياً. نستخدمه مرجعاً تعليمياً لـSingle-Cycle structure فقط، وننشئ RTL جديداً بمصفوفة تحكم صحيحة تغطي 53 تعليمة والامتيازات المطلوبة.

## 6. تحليل مكونات كود HDL المصاحب

الأرشيف يضم أمثلة SystemVerilog وVHDL عديدة. تم تحديد تكرارات في أسماء الوحدات مثل `mux2`, `mux4`, `fulladder`, `flopr`, `regfile`, `adder`, `multiplier`, و`ahb_lite`، إضافة إلى وحدات فرعية متطابقة الأسماء في مشاريع AHB. هذا طبيعي في حزمة تعليمية من تمارين وفصول منفصلة.

**خطر مهم:** لا تستخدم `glob *.sv` أو `glob *.vhd` على مجلد الكتاب كله. سيسبب ذلك duplicate module/entity errors، كما سيضم top-level وtestbench وملفات لوحات غير مطلوبة. اختر ملفات المشروع النهائي فقط في QSF/ملف compile list.

تصنيف الكود:
- Combinational: gates, muxes, adders, comparators, decoder, priority logic. مفيدة للتعلم والتصميم النظري.
- Sequential: flop/flopr/flopenr/synchronizer/counter. مفيدة لفهم reset/enable وCDC، لكن راجع polarities وتوقيت الحافة.
- FSM: Moore/Mealy/divideby3. دراسة فقط أو للمحيط؛ لا تحكم instruction execution في Single-Cycle.
- Multiplier examples: signed/unsigned 32-bit concepts، لكن يجب التحقق من MUL/MULH/MULHSU/MULHU كلها ومقارنة النتيجة المرجعية.
- RAM/ROM/Register File: مرجع لطرائق memory models؛ يحدد توقيت القراءة/الكتابة صراحةً في الواجهة.
- AHB-Lite: مرجع مستقبلي لتصميم interconnect/MMIO، لا يدخل في أول نسخة core.
- VGA/7-seg/audio/Simon: أمثلة طرفيات غير لازمة في النواة؛ تحفظ للتعلم لاحقاً.

## 7. تدقيق النواة الطلابية القديمة

أرشيف `RV32IM_Student_Integrated_Core_v1` يحتوي في `src/` على وحدات منها: `riscv_soc.sv`, `riscv_core.sv`, `main_fsm.sv`, `control_unit.sv`, `instr_decoder.sv`, `alu.sv`, `alu_decoder.sv`, `ImmGen.sv`, `branch_comparator.sv`, `multiplier.sv`, `divider.sv`, `load_store_unit.sv`, `csr_bank.sv`, `memory.sv`, وملفات سجلات/MUX.

الحقائق المؤكدة من الكود:
- `main_fsm.sv` يعرّف 19 حالة تشمل `S_FETCH`, `S_DECODE`, `S_EXEC`, `S_ADDR`, `S_MEM_READ`, `S_MEM_WRITE`, `S_WB`, `S_BRANCH`, `S_JAL`, `S_JALR1`, `S_JALR2`, `S_MUL`, `S_DIV_START`, `S_DIV_WAIT`, `S_DIV_WB`, `S_CSR`, `S_TRAP`, `S_MRET`, `S_INTR`.
- `divider.sv` iterative restoring divider بواجهة `start/busy/done` وعدّاد iteration. لا يحقق DIV/REM في دورة واحدة.
- `riscv_core.sv` يسجل IR/A/B/ALUOut/MDR وبعض نتائج الضرب والقسمة عبر حالات التنفيذ، ويربط FSM والتحكم؛ هذا نموذج multi-cycle.
- بعض وحداته combinational المرشحة للدراسة/إعادة التصميم: ALU، ImmGen، branch comparator، multiplier، بعض LSU/CSR logic. إعادة الاستخدام مشروطة بمراجعة الواجهات والسلوك والاختبارات، لا بالاسم فقط.
- `memory.sv` نموذج 64×32 في RTL بقراءة `always_comb` وكتابة `always_ff`; هذا behavior model وليس إثبات تقنية memory target أو RAM primitive معينة.
- LSU يدعم byte/half/word وsigned/unsigned loads، لكنه يحتاج مراجعة عروض الإشارات ومحاذاة الوصول وbyte enables؛ كانت هناك سابقاً تحذيرات Quartus عن signed/unsigned shift/truncation في نسخة من المشروع.
- multiplier combinational، مرشح للمرجعية الحسابية؛ يجب اختباره على كل signedness والحدود.
- CSR bank في النسخة القديمة لا يكفي وحده لإثبات التزام كامل بالمواصفة؛ يجب التحقق من مجموعة CSR والبتات والـread-only/write masks وtrap sequencing.
- 7 testbenches متاحة؛ الاختبار المتكامل المعروف يحقق SW/LW وMUL/DIV/REM وBEQ وبعض ADDI فقط، وليس 53 تعليمات.

**لا تنسب نتائج هذه النواة القديمة إلى Single-Cycle.**

## 8. ضبط نطاق التعليمات 53

القائمة النهائية محفوظة في `INSTRUCTION_MATRIX_53.csv`. المجموع:
- RV32I selected subset: 39.
- RV32M: 8.
- Zicsr: 6.
- Total = 53.
- `MRET` خارج العدد، لكنه جزء من مسار العودة إذا دعمت Machine-mode traps/interrupts.
- `FENCE` مستبعد من الـ39؛ `FENCE.I` من Zifencei وليس من RV32I base. لا ندعي full RV32I/RV32IM compliance.

### 8.1 39 من RV32I

R-type: `ADD SUB SLL SLT SLTU XOR SRL SRA OR AND` (10).  
I-ALU: `ADDI SLTI SLTIU XORI ORI ANDI SLLI SRLI SRAI` (9).  
Load: `LB LH LW LBU LHU` (5).  
Store: `SB SH SW` (3).  
Branch: `BEQ BNE BLT BGE BLTU BGEU` (6).  
Jump: `JAL JALR` (2).  
U-type: `LUI AUIPC` (2).  
System: `ECALL EBREAK` (2).  
Total 39.

### 8.2 RV32M الثماني

`MUL MULH MULHSU MULHU DIV DIVU REM REMU`.

قواعد corner cases المهمة في M:
- القسمة على صفر: quotient كل البتات 1، remainder يساوي dividend.
- overflow الموقّع `INT_MIN / -1`: quotient = `INT_MIN`, remainder = 0.
- signed quotient truncates toward zero؛ remainder له إشارة dividend (عندما divisor غير صفر).
- MULH/SU/U يجب أن تحسب signedness مختلفة بدقة؛ لا يكفي cast غير مدروس.

### 8.3 Zicsr الست

`CSRRW CSRRS CSRRC CSRRWI CSRRSI CSRRCI`.  
مصدر immediate هو zimm[4:0] من حقل rs1، وليس قيمة سجل. يجب تطبيق قواعد suppress write عند source صفر في CSRRS/CSRRC والـimmediate variants، وقواعد قراءة CSR القديمة والوجهة rd وفق المواصفة. لا تسمح بكتابة CSR غير معتمد أو read-only دون trap حسب access rules.

## 9. المعمارية المقترحة المستقلة عن اللوحة

### 9.1 تعريف Single-Cycle بدقة

كل تعليمة قانونية مدعومة تبدأ من PC الحالي، وتجلب وتفك وتقرأ operands وتحسب result/target وتقرأ load data أو CSR، ثم **تثبت كل أثرها المعماري عند الحافة النشطة التالية**. لا توجد `S_FETCH` ثم `S_DECODE` ثم `S_EXEC` على دورات منفصلة، ولا `start/busy/done` لعملية حسابية تمتد على عدة دورات.

هذا لا يعني أن المعالج بلا سجلات؛ PC وRegister File وData Memory وCSRs تبقى state elements وتُكتب على الحافة. الذي يحدث بين الحافتين هو منطق تجميعي combinational.

### 9.2 Datapath block list

1. PC register.
2. Abstract Instruction Memory interface with combinational read in the simulation contract.
3. Instruction decoder + legality checking.
4. Immediate Generator I/S/B/U/J/Z.
5. 32×32 Register File: two combinational read ports, one synchronous write port, x0 hardwired zero.
6. Operand selection muxes.
7. ALU (add/sub/logic/shifts/comparisons/address arithmetic).
8. Branch comparison and target calculation.
9. JAL/JALR target/link calculation.
10. RV32M combinational arithmetic unit.
11. Load/Store Unit for lane extraction/extension/store masks.
12. Abstract Data Memory: combinational read, synchronous write in the baseline simulation contract.
13. Writeback mux (ALU/load/PC+4/CSR/M result).
14. CSR read/modify/write logic.
15. Synchronous exception/trap detection and next-PC selection.
16. External interrupt pending/enable and MRET return logic.
17. Architectural retire/trace outputs for verification.

### 9.3 Memory contract — platform-agnostic

في هذه المرحلة نحدد فقط contract وظيفياً للمحاكاة:
- instruction word متاح combinationally بالنسبة إلى PC (مع حدود عنوان/محاذاة واضحة).
- data read متاح combinationally بالنسبة إلى عنوان الحساب قبل الحافة.
- data write تنفذ عند الحافة مع byte enables.
- نفصل IMEM عن DMEM في نموذج الاختبار لتجنب structural conflict.

هذا **ليس حكماً** على أن أي FPGA أو ذاكرة مستقبلية تحقق ذلك مادياً. إنه contract يتيح تطوير النواة والتحقق من semantics دون اختيار لوحة. بعد قبول core ندرس المنصات ونقرر إن كان wrapper/technology mapping يحقق الشرط أم يستلزم تعديل نطاق أو clocking/architecture. لا نستورد افتراضات M9K/BRAM/SDRAM أو لوحة بعينها الآن.

### 9.4 RV32M دون multi-cycle

للمحافظة على Single-Cycle الصارم، يجب أن تكون جميع نتائج M تجميعية بالكامل:
- Multiply: 32×32 product كامل 64-bit، ثم اختيار low/high 32 وفق signed/unsigned.
- Divide: بنية combinational unrolled (مثلاً 32-stage combinational restoring/non-restoring) أو خوارزمية combinational مكافئة. لا iteration clocked. يجب قياس عمق المنطق وزمن المسار لاحقاً.
- إذا تعذر إغلاق التوقيت أو الموارد بعد قياس فعلي، لا نخفي ذلك باستخدام multi-cycle divider؛ نرفع قراراً موثقاً لإعادة تصميم divider أو التفاوض رسمياً على المتطلبات. لكن الهدف الحالي يظل 53 تعليمة Single-Cycle.

### 9.5 Interrupts/CSR

تُعامل المقاطعة كحدث يؤخذ عند حد architectural instruction boundary، وليس في منتصف combinational instruction. تحتاج المنظومة تعريفاً واضحاً لـ:
- sampled/pending IRQ input (يصل synchronous إلى core؛ عبور الساعة يُعالج في wrapper/CDC عند التكامل).
- تمكين عام `mstatus.MIE` وتمكين المصدر `mie.MEIE` وpending bit `mip.MEIP` وفق المواصفة.
- تحديث `mepc`, `mcause`, `mstatus` (حقول MIE/MPIE/MPP)، واختيار PC من `mtvec`.
- `MRET` يعيد MIE من MPIE ويعيد PC من mepc وفق قواعد privileged ISA.
- سياسة `mtvec` (direct فقط أم vectored) تُثبت في CSR spec.
- الأولوية بين synchronous exceptions وinterrupts، وما إذا كانت IRQ تُقبل بعد إكمال التعليمة الحالية.

`ECALL/EBREAK` استثناءات synchronous وليستا external hardware interrupts.

## 10. Pipeline الاختياري

يبدأ فقط بعد تسليم Single-Cycle v1 واجتياز جميع بوابات القبول. ستكون نسخة منفصلة (branch/tag أو folder مستقل) لا تستبدل baseline. يدرس Harris Ch7 وLec12/Lec13 المراحل IF/ID/EX/MEM/WB، وسجلات الفصل، forwarding, hazard detection, load-use stall, branch flush, precise exceptions. نحتاج قياس throughput/clock frequency وتوثيق الفوائد/التكلفة. لا يُسمح للمشروع بأن يفقد نواة Single-Cycle مكتملة بسبب البدء المبكر في Pipeline.

## 11. أدوات التطوير والتحقق

- SystemVerilog: اللغة المرجعية للـcore والـtestbench.
- Questa/ModelSim: المحاكي الأساسي لتشغيل testbenches والـwaveforms. Quartus لا يبدل دور المحاكي؛ NativeLink يربط إعداد تشغيل المحاكاة.
- Quartus: Analysis & Synthesis لفحص elaboration/synthesizability والموارد inferred. بعد اختيار المنصة يمكن Fitter/TimeQuest/Pin Planner.
- Verilator: lint/static checks ومحاكاة مناسبة للخصائص المدعومة؛ لا يعد بديلاً مطابقاً لكل simulator semantics.
- Icarus: فحص/محاكاة إضافية إذا كانت ميزات SystemVerilog المستخدمة مدعومة؛ لا نفترض دعمه الكامل لكل constructs.
- GTKWave: عارض موجات، وليس محاكي.
- GHDL: خاص بـVHDL. لا يلزم في baseline SystemVerilog إلا إذا قررنا اعتماد وحدات VHDL.
- Yosys/OSS CAD Suite: بدائل/تحليلات مستقلة مفيدة، لكنها لا تعادل Quartus family-specific fit/timing.

**حالة الأدوات في بيئة التدقيق الحالية:** لم تكن `quartus_sh`, `vsim`, `vlog`, `iverilog`, `verilator`, `ghdl`, `yosys` متاحة في PATH وقت الفحص. لذلك لم تُشغل RTL ولا Quartus هنا. يجب تشغيل كل أمر محاكاة/تجميع محلياً على جهاز المستخدم وتسجيل الـlogs.

## 12. خطة التحقق والقبول

### بوابة A — RTL compile/lint
- قائمة ملفات محددة صريحة، لا wildcard على مجلد المراجع.
- لا duplicate modules أو missing sources.
- لا latch inference غير مقصود، ولا undriven nets، ولا width/sign warnings غير مفسرة، ولا combinational loops.
- default assignments لكل outputs في always_comb.
- reset/clock strategy معلنة.

### بوابة B — Unit tests
- ImmGen لكل نوع I/S/B/U/J وbit patterns الحدودية.
- Decoder لكل instruction والـillegal encodings.
- ALU لكل op مع signed/unsigned edge vectors.
- RF read/write وx0 وread-during-write semantics.
- LSU load/store lane masks/sign extension/alignment.
- M extension exhaustive directed + randomized differential tests.
- CSR read/modify/write/zero-source/read-only/illegal CSR.
- PC/branch/jump address calculations.

### بوابة C — Instruction-level architectural tests
لكل تعليمة من الـ53 اختبار مستقل على الأقل، بالإضافة إلى متجهات boundary. يجب أن يطابق trace: PC_before, instruction, PC_after, rd_write, memory_write, CSR_write, trap cause.

### بوابة D — Integration / directed programs
- ALU dependency chains.
- load → ALU → store.
- branch taken/not-taken and nested control flow.
- JAL/JALR link and target.
- M instructions with results consumed immediately.
- CSR sequences: write/read/set/clear.
- ECALL/EBREAK/illegal traps and MRET.
- external IRQ while enabled/disabled/pending.
- watchdog for hang and program termination marker.

### بوابة E — Randomized differential regression
- Golden reference functions in Python or a trusted RISC-V ISA simulator.
- seeded random tests with reproducible seeds.
- compare retirement trace instruction-by-instruction.
- random memory alignment/lane and branch offsets.
- directed corner-case pool plus randomized operand vectors.

### بوابة F — Quartus analysis
- compile production RTL only.
- review every warning, including inferred latches, unassigned signals, truncations, signedness, unintended memories, stuck outputs.
- archive `.rpt`, `.smsg`, `.qsf`, `.sdc`, source manifest, tool version.
- no Fitter/Pin/timing claims until target device is picked.

### بوابة G — Platform selection later
Only once the board is chosen: device, I/O, pin assignments, clock constraints, I/O standard, memory/ROM technology, timing closure, physical test. The core design shall remain decoupled through wrappers.

ملف `VALIDATION_TEST_MATRIX.csv` يحتوي 53 اختبار instruction-level ومواضيع structural/integration/edge-case إضافية.

## 13. خارطة الطريق التنفيذية المعدلة

| المرحلة | المخرجات | شرط الخروج |
|---|---|---|
| 0. تثبيت المتطلبات | 53-list + CSR/trap policy + memory contract + reset/PC map | مراجعة كل encoding والسلوك |
| 1. Architecture spec | block diagram + signal table + next-PC priority + writeback map | لا إشارة غامضة ولا مسار غير محدد |
| 2. Golden model | Python reference for ALU/M/LSU/CSR/PC | directed + randomized pass |
| 3. RTL skeleton | PC/RF/IMEM/decoder/ImmGen/ALU/branch/writeback | ADDI/ADD/SUB/JAL/branch pass |
| 4. RV32I dataflow | loads/stores, byte lanes, all selected I/R/U/branch/jump | 39 instructions pass |
| 5. RV32M | 4 multipliers + 4 divider/remainder paths combinational | 8 instructions pass, no latency state |
| 6. Zicsr and traps | CSR bank, ECALL/EBREAK/illegal, MRET, external IRQ | precise architectural test pass |
| 7. Core regression | all 53, programs, randomized checks, coverage report | stable regression, no critical RTL warning |
| 8. Quartus generic analysis | project manifest + analysis/synthesis logs | all warnings dispositioned |
| 9. System/peripheral layer | optional MMIO/UART/I²C only if requirement confirmed | CPU acceptance unaffected |
| 10. Platform choice | compare candidate boards against measured resource/timing/IO needs | board decision based on evidence |
| 11. Optional pipeline | separate pipelined version if time remains | Single-cycle final already frozen |

## 14. أخطاء يجب منعها في النسخة الجديدة

1. إعادة استخدام FSM الـ19 حالة أو divider `start/busy/done` في Single-Cycle.
2. ادعاء دعم كامل RV32I مع غياب FENCE، أو تسمية subset كامل RV32IM.
3. تسمية 53 instruction count دون إدراج قائمة الأسماء؛ القائمة مثبتة هنا.
4. اعتبار `MRET` ضمن Zicsr أو ضمن 53.
5. اعتبار ECALL/EBREAK external IRQ.
6. استخدام X كقيمة default لواجهات التحكم production RTL؛ يجب تحديد illegal trap/benign outputs.
7. compile لكل ملفات Harris معاً: توجد duplicate module names وtop-level/testbench في أكثر من ملف.
8. استخدام QSF من DE0-CV أو BOM RED-V كلوحة المشروع؛ لم يتم اختيار لوحة.
9. نقل رقم 4462 Logic Cells أو slack من مشروع قديم إلى المعالج الجديد.
10. القول إن 500k Python vectors هي RTL simulation؛ هي reference-model checks فقط.
11. القول إن Quartus 0 errors يعني functional correctness.
12. وصف أي اختبار على أنه PASS قبل تشغيله وتخزين الـlog/seed/waveform.

## 15. حالة المشروع الفعلية الآن

- المكتبة والأرشيفات الأصلية: متاحة ومحفوظة.
- الدراسة المرجعية: مصادر كثيرة تمت فهرستها وتصنيفها.
- old core: multi-cycle reference only.
- final Single-Cycle RTL: غير موجود/لم يثبت اكتماله في الملفات التي راجعناها.
- 53 instruction implementation test: لم يثبت تشغيله.
- Questa RTL simulation of new core: لم يجر بعد لأن النواة الجديدة لم تُبنَ.
- Quartus synthesis of new core: لم يجر بعد.
- board selection: مؤجل بالكامل.

## 16. القرار العملي النهائي الآن

لا نعدل FSM القديمة لتصبح أحادية الدورة. نثبت وثيقة ISA/CSR/trap contract، نصمم interface للذاكرة المحاكية ذات القراءة التجميعية، نكتب golden model واختبارات، ثم نبني RTL جديداً. تستخدم كود Harris لتعليم المسار فقط، وكود الطلاب القديم مصدراً انتقائياً للأفكار التي تثبت صلاحيتها، والمواصفات الرسمية مرجعاً نهائياً للسلوك.

**لا يُفتح مسار Pipeline قبل إنجاز وتسليم Single-Cycle 53 instruction core ومحاكاته واجتياز مصفوفة القبول.**