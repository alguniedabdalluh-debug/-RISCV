> **تنبيه تحديث إلزامي:** كُتب هذا الدليل عندما كانت مصفوفة المشروع 53 مدخلاً وتستبعد FENCE. أضيفت FENCE لاحقاً إلى النواة ومصفوفة القبول واختبار `tb_fence.sv`. الحالة الحالية هي 54 تعليمة (40 RV32I تشمل FENCE + 8 RV32M + 6 Zicsr)، مع MRET خارج العد وFENCE.I غير مدعومة. هذا الدليل يحتفظ بشرح الأساسيات؛ عند أي تعارض في النطاق أو الحالة أو الملف المرجعي، تُقدّم `docs/IMPLEMENTATION_STATUS.md` و`docs/ISA_BASELINE.md` و`docs/PROJECT_HANDOFF_2026-12-08.md`. كذلك لغة البرمجة C يجب تمييزها عن امتداد RISC-V C المضغوط: تطبيق C bare-metal عبر GCC ما زال مطلوباً ولم يثبت بعد. أُضيف اختبار CPU↔UART polling ناجح (TX 0xA5 وRX 0x3C) في CI #719/#728؛ لكنه لا يثبت UART ISR أو واجهة PC.

# الدليل الدراسي والهندسي الشامل
# تصميم معالج RISC-V RV32IM + Zicsr أحادي الدورة — 54 مدخلاً في مصفوفة ISA

**مرجع تأسيسي تعليمي | 1 ديسمبر 2026 | خضع تحديث ISA لاحق في 8 ديسمبر 2026**

> هذا الدليل هو مرجع تصميم وتعليم وتنفيذ. لا يفترض أي لوحة أو FPGA أو pinout. جميع الواجهات الخارجية والذاكرة الفيزيائية مؤجلة. الهدف هو بناء RTL صحيح ومحاكاته والتحقق منه أولاً.

## الفهرس
1. هدف المشروع وحدود النطاق
2. أساسيات المعمارية وISA
3. مقارنة Single-Cycle وMulti-Cycle وPipeline
4. نموذج Single-Cycle من الحافة إلى الحافة
5. بناء Datapath
6. فك التعليمات وImmediate Generator
7. Register File وALU وBranch/Jump
8. Load/Store ونموذج الذاكرة المجرد
9. RV32M: الضرب والقسمة التجميعية
10. Zicsr وMachine traps/interrupts/MRET
11. التنظيم المقترح لملفات RTL
12. SystemVerilog coding discipline
13. خطة Questa/ModelSim والمحاكاة
14. Quartus والتحليل والتركيب
15. نظام الاختبارات والتغطية
16. مراحل التنفيذ وبوابات القبول
17. Pipeline كتحسين اختياري
18. المراجع وطريقة الاستفادة منها

## 1. هدف المشروع وحدود النطاق

الهدف هو تصميم نواة تنفيذ 32-bit RISC-V، تسميتها الدقيقة في المشروع:

**RV32I-selected(39) + RV32M(8) + Zicsr(6), machine-mode trap/interrupt support as specified, Single-Cycle implementation.**

المصفوفة الحالية 54 مدخلاً: 40 RV32I (تشمل FENCE) + 8 RV32M + 6 Zicsr. `FENCE.I` امتداد منفصل (Zifencei) ولا يدعمه المشروع. `MRET` تعليمة privileged خارج عدد 54 وتستخدم للعودة من trap/interrupt. لا يعني العدد شهادة RISC-V ACT أو امتثالاً شاملاً لكل privileged/platform features.

### 1.1 قائمة التعليمات

**RV32I selected (39):**
- R: ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND.
- I arithmetic/logical: ADDI, SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI.
- Load: LB, LH, LW, LBU, LHU.
- Store: SB, SH, SW.
- Branch: BEQ, BNE, BLT, BGE, BLTU, BGEU.
- Jump: JAL, JALR.
- U: LUI, AUIPC.
- System synchronous exception: ECALL, EBREAK.

**RV32M (8):** MUL, MULH, MULHSU, MULHU, DIV, DIVU, REM, REMU.

**Zicsr (6):** CSRRW, CSRRS, CSRRC, CSRRWI, CSRRSI, CSRRCI.

`MRET` خارج العدد 54. FENCE مدعومة؛ FENCE.I غير مدعومة لأنها من Zifencei.

## 2. أساسيات المعمارية وISA

### 2.1 ISA مقابل Microarchitecture

ISA تحدد السلوك المرئي للمبرمج: ترميز التعليمة، سجلاتها، نتائج العمليات، استثناءاتها، عناوين الذاكرة، والـCSR. Microarchitecture هي الدوائر التي تحقق ذلك السلوك: PC, RF, decoder, ALU, datapath, memory interface, control logic.

يمكن لتنفيذ Single-Cycle وMulti-Cycle وPipeline أن يحقق ISA واحدة. اختلافها ليس في معنى ADD أو LW بل في توزيع العمل على الزمن، مشاركة الموارد، latency، throughput، وزمن الساعة.

### 2.2 حالة المعالج المعمارية

- PC بعرض 32 بت.
- 32 سجل integer بعرض 32 بت: x0..x31. x0 دائماً صفر.
- instruction word بعرض 32 بت. لا يوجد RVC/امتداد C في النطاق؛ لذا IALIGN=32 عند اعتماد هذا الخيار.
- ذاكرة byte-addressed، Little-endian.
- عمليات 32-bit modulo arithmetic عند الجمع/الطرح حيث تنص ISA.
- Privilege target مبدئياً Machine mode فقط؛ لا S-mode/U-mode ولا VM/MMU.

### 2.3 صيغ التعليمات

- R: `funct7 | rs2 | rs1 | funct3 | rd | opcode`.
- I: `imm[11:0] | rs1 | funct3 | rd | opcode`.
- S: `imm[11:5] | rs2 | rs1 | funct3 | imm[4:0] | opcode`.
- B: أجزاء immediate مبعثرة؛ إعادة ترتيبها بدقة ثم sign extend مع صفر bit0.
- U: `imm[31:12] | rd | opcode` ثم الإزاحة 12 بت.
- J: immediate مبعثر وإشارة sign extend، ثم bit0=0.

أخطاء immediate generator من أخطر أخطاء RISC-V: لا تعامل كل immediate كـI-type. اختبر كل bit field منفرداً، خصوصاً B/J sign bit وبت imm[11] في B/J.

## 3. المقارنة بين أنواع المعالجات

### 3.1 Single-Cycle — هدف المشروع

كل تعليمة كاملة تنفذ بين حافتين متتاليتين؛ آثارها المعمارية تثبت في الحافة التالية. CPI=1 نظرياً، لكن زمن الدورة يغطي أبطأ تعليمة/مسار. لا توجد FSM تنقل التعليمة عبر حالات متعاقبة. كل paths المطلوبة في تعليمة واحدة تعمل بالتوازي تجميعياً.

مزاياه: نموذج زمني واضح، تحكم أقل تعقيداً من FSM multi-cycle أو hazard logic pipeline، سهولة ربط التحقق بتعليمة واحدة.

عيوبه: datapath عريض وموارد متوازية، الساعة بطيئة مقارنةً بتنفيذ يقسم العمل، وDIV/LW قد يحددان المسار الحرج.

### 3.2 Multi-Cycle — للمقارنة فقط

تقسم التعليمة إلى micro-operations على عدة دورات، وتستخدم FSM وسجلات مؤقتة مثل IR/A/B/ALUOut/MDR. يسمح بمشاركة ALU أو memory path، وقد يخفض زمن الدورة، لكنه يرفع CPI ويجعل التحكم وتسلسل الحالات أكثر تعقيداً.

الأرشيف القديم الذي يملك FSM بـ19 حالة وdivider iterative هو مثال متعدد الدورات؛ لا يعتبر نسخة من هدفنا.

### 3.3 Pipelined — تحسين اختياري بعد إكمال الأساس

تعمل تعليمات متعددة متداخلة في مراحل IF/ID/EX/MEM/WB مع pipeline registers. latency instruction تمتد مراحل، لكن throughput يمكن أن يصل إلى تعليمة في كل دورة بعد امتلاء الخط عند عدم وجود stalls.

يتطلب forwarding, hazard detection, stalls, flushes, branch control, precise exception/interrupt handling. لا يبدأ قبل قبول نسخة Single-Cycle.

### 3.4 الأداء

`Execution Time = Instruction Count × CPI × Clock Period`.

في Single-Cycle CPI=1، لكن Clock Period طويل. في Multi-Cycle CPI متغير؛ في Pipeline throughput يرتفع لكن latency والحاجة لمعالجة hazards تزيد. لا نقارن الموارد بأرقام تقديرية غير موثقة؛ يجب استخراجها من تقرير synthesis/fitter عند اختيار target.

## 4. نموذج Single-Cycle من الحافة إلى الحافة

افترض حافة rising edge رقم n:
1. عندها يصبح PC الحالي مستقراً من سجل PC.
2. IMEM يعيد instruction combinationally من PC.
3. decoder يحدد نوع التعليمة وصحتها.
4. RF يعيد rs1 وrs2 combinationally.
5. ImmGen يولد immediate المناسب.
6. ALU/M unit/branch unit تحسب النتيجة أو العنوان.
7. DMEM/CSR read يعيدان القيم combinationally عند الحاجة.
8. writeback mux يحدد قيمة rd، وnext-PC logic يحدد PC التالي.
9. عند الحافة rising التالية، تثبت جميع الكتابات المقصودة معاً: PC، RF، DMEM، CSR/trap registers.

لا يُسمح أن تنتظر التعليمة دورة إضافية. واجهات الذاكرة في نموذج التحقق يجب أن تصرح بأن read combinational، وwrite عند الحافة. هذا contract للتصميم والمحاكاة فقط، ولا يفترض منصة فيزيائية.

## 5. بناء Datapath

### 5.1 PC وNext-PC

احسب بالتوازي:
- `pc_plus4 = pc + 4`.
- `branch_target = pc + imm_b`.
- `jal_target = pc + imm_j`.
- `jalr_raw = rs1 + imm_i`; `jalr_target = {jalr_raw[31:1],1'b0}`.
- trap target من mtvec وفق mode المعتمد.
- return target من mepc لـMRET.

بعد فحص الشروط/الأولوية، يختار `next_pc`. لا تستخدم ALU واحدة مشتركة بشكل يفرض serialize عدة عمليات؛ في Single-Cycle يمكن تنفيذ أكثر من adder/comparator بالتوازي أو تنظيم منطق mux حسب التوقيت/المساحة.

### 5.2 Register File

- 32 × 32-bit.
- read ports اثنان، combinational.
- write port واحد، synchronous على active edge.
- x0 hardwired zero في القراءة وممنوع تغييره في الكتابة.
- register index من 5 bits.
- يجب تعريف read-during-write behavior: إذا rs1/rs2 يساوي rd في نفس التعليمة، operand هو القيمة القديمة (لأن القراءة قبل الحافة)؛ التعليمة الحالية لا تعتمد على قيمة rd الجديدة إلا بتعليمات ISA خاصة، وهذا يطابق نموذج state transition.

### 5.3 ALU

عمليات: add, sub, and, or, xor, sll, srl, sra, slt, sltu، ومقارنات branch إذا لم تستخدم comparator منفصلاً.

الانتباه إلى SystemVerilog signedness: لا تترك مقارنة unsigned تتحول إلى signed بسبب cast، ولا تجعل arithmetic right shift منطقيًا بسبب type unsigned. اجعل widths صريحة و`$signed` في المواضع المحددة.

## 6. Decoder وImmediate Generator

لا تجعل decoder ينتج إشارات لا تُستخدم أو قيم X في hardware path. عرّف enum لـoperation/result source/imm source، و`instr_legal` واضح. لكل opcode تحقق من funct3/funct7/imm[11:5]، وليس opcode وحده. حالات غير المدعوم تنتج illegal instruction trap بلا الكتابة إلى RF/Memory/CSR.

Immediate tests:
- I sign: 0x000, 0x7FF, 0x800, 0xFFF.
- S fields split between [31:25] and [11:7].
- B immediate reorder with sign and imm[11], imm[12].
- U upper 20 bits shifted 12.
- J immediate reorder with 21-bit signed offset and bit0 zero.
- Zimm from instr[19:15].

## 7. Load/Store

Little-endian byte-lane mapping:
- byte offset 0 → bits [7:0], offset 1 → [15:8], offset 2 → [23:16], offset 3 → [31:24].
- halfword offsets 0 and 2 only when naturally aligned.
- word offset 0 only if natural alignment required.

Loads:
- LB/LH sign extend.
- LBU/LHU zero extend.
- LW 32 bits.

Stores:
- SB selects one byte lane and corresponding byte enable.
- SH selects two lanes; alignment check.
- SW enables four bytes.

**يجب تثبيت سياسة misaligned access:** الخيار الموصى به في أول نسخة هو trap للعنوان غير المحاذي، ما لم تتطلب المواصفة/المشرف غير ذلك. لا تقم بتقسيم misaligned load إلى عمليتين ذاكرة دون تعريف صريح؛ هذا قد يغير atomicity والزمن.

Memory model baseline: async instruction/data read and edge-triggered writes. Physical implementation and memory inference are not chosen now.

## 8. RV32M — حساب كامل داخل الدورة

### 8.1 الضرب

كوّن full product بعرض 64 بت. Signedness لكل variant:
- MUL: low product bits; low bits identical signed/unsigned multiplication.
- MULH: signed × signed, high word.
- MULHSU: signed rs1 × unsigned rs2, high word.
- MULHU: unsigned × unsigned, high word.

Test values include 0, 1, -1, 0x80000000, 0x7fffffff, 0xffffffff, and mixed sign patterns. Compare against arbitrary-precision integer model.

### 8.2 القسمة والباقي

- DIV signed quotient truncates toward zero (not floor division).
- REM uses `r = dividend - quotient × divisor` for nonzero divisor and sign follows dividend.
- DIVU/REMU unsigned.
- Divisor zero: quotient all ones; remainder equals dividend.
- signed overflow INT_MIN / -1: quotient INT_MIN; remainder zero.

لكي تبقى Single-Cycle، يجب أن تكون دائرة divider combinational بالكامل (unrolled 32 iterations combinationally, not 32 clocks). هذا يخلق عمقاً منطقياً كبيراً، وهو من أكبر risks timing. لا نستخدم `start`, `busy`, `done`, أو clocked iteration. بعد RTL، يجب قياس أسوأ مسار ونقرر architecture-level tuning قبل board selection.

## 9. Zicsr وMachine traps وinterrupts وMRET

### 9.1 تعليمات Zicsr

عمليات CSRRW/CSRRS/CSRRC وimmediate forms تقرأ القيمة القديمة للـCSR وتعيدها إلى rd عند شروط القراءة، وتولد قيمة جديدة وفق write/set/clear. في immediate forms يستخدم حقل rs1 كـzimm صغير 5-bit وليس RF value.

قواعد source zero مهمة: CSRRS/CSRRC (وكذلك immediate forms عند zimm=0) لا تكتب CSR، وهذا مهم إذا كانت CSR read-only أو لها side-effect. CSRRW semantics تختلف ولا ينبغي تطبيق suppression نفسها عشوائياً. يجب برمجة قواعد rd=x0 وCSR read/write enable على أساس المواصفة الرسمية.

### 9.2 Machine CSR minimum

الحد الأدنى المقترح للفحص، لا يعني أن كل CSR يجب دعمه بلا قيود:
- mstatus: MIE, MPIE, MPP والحقول المطلوبة.
- mie: MEIE للـexternal M-mode interrupt.
- mip: MEIP pending view من external input أو pending state.
- mtvec: trap vector base/mode.
- mepc: saved PC for return.
- mcause: cause + interrupt flag.
- mtval: optional trap value, لكن إذا أدرج في النطاق يجب تحديد semantics.

لكل CSR حدد address, implemented bits, writable mask, read-only bits, reset value, privilege. CSR غير معروف أو access غير مسموح يؤدي illegal instruction/appropriate trap وفق المواصفة.

### 9.3 Trap precision

الاستثناء synchronous سببه التعليمة الحالية (ECALL, EBREAK, illegal instruction, misaligned/access fault). المقاطعة asynchronous وتؤخذ عند boundary محددة بعد إنهاء instruction الحالية. يجب تعريف `mepc` بدقة ليشير إلى العنوان الذي ينبغي استئناف التنفيذ منه. يجب ألا تقع memory write أو register write للتعليمة faulted إذا تتطلب ISA إلغاءها.

### 9.4 MRET

MRET خارج عدد 54. وظيفته restore privilege/status state والانتقال إلى mepc وفق privileged architecture. لا تخلط MRET مع Zicsr الست.

## 10. التنظيم المقترح للـRTL

```text
rv32im_single_cycle/
  rtl/
    rv32im_sc_core.sv
    rv32im_sc_control.sv
    rv32i_decoder.sv
    rv32i_immgen.sv
    rv32i_register_file.sv
    rv32i_alu.sv
    rv32i_branch_unit.sv
    rv32m_mul_comb.sv
    rv32m_div_comb.sv
    rv32i_load_store.sv
    rv32zicsr_bank.sv
    rv32_trap_unit.sv
    memory_if.sv
  sim/
    imem_model.sv
    dmem_model.sv
    program_loader.sv
  tb/
    tb_immgen.sv
    tb_decoder.sv
    tb_alu.sv
    tb_register_file.sv
    tb_load_store.sv
    tb_rv32m.sv
    tb_zicsr.sv
    tb_trap_irq.sv
    tb_core_53.sv
    tb_programs.sv
  reference/
    isa_reference.py
    encode_instructions.py
  quartus/
    rv32im_sc.qpf
    rv32im_sc.qsf
    timing.sdc  (template only until target chosen)
  docs/
```

هذه أسماء تنظيمية مقترحة وليست ملفات تم إنشاؤها في الأرشيف القديم. حافظ على قائمة compile source explicit. Avoid wildcard over reference archive.

## 11. SystemVerilog coding discipline

- `always_comb` لمنطق decode/dataflow فقط، مع default assignments لكل outputs في أول block.
- `always_ff @(posedge clk)` لتحديث PC/RF/CSR/Memory state. reset behavior واضح.
- لا تستخدم `logic` widths غير متسقة؛ عرّف localparams وtypedef enums.
- استخدم `unique case` فقط عندما تكون exclusivity مضمونة ومقصودة؛ لا تسمح synthesis x default to hide illegal combinations.
- افصل `instr_legal` عن control decode.
- اكتب `valid` signals واضحة لكل write intent.
- لا تستخدم nonblocking assignment في combinational block ولا blocking في sequential state إلا لسبب واضح ومراجع.
- عرّف signedness باستخدام `$signed()`/`$unsigned()` وwide intermediate variables.
- parameterize IMEM/DMEM depth and reset vector for simulation; keep physical board wrapper outside core.
- avoid inferred latches; avoid incomplete assignment and combinational feedback loops.
- comments تشرح why semantics، لا تكرر اسم signal.

## 12. Questa/ModelSim simulation flow

Questa/ModelSim هو المحاكي. Quartus يدير المشروع والتحليل، ويمكن ربطه بالمحاكي عبر NativeLink؛ ليس Quartus نفسه بديلاً عن testbench simulator.

مخطط generic (تعدّل أسماء الملفات والـtop حسب المشروع الفعلي):

```tcl
vlib work
vlog -sv rtl/rv32i_register_file.sv
vlog -sv rtl/rv32i_alu.sv
vlog -sv rtl/rv32i_immgen.sv
vlog -sv rtl/rv32i_decoder.sv
vlog -sv rtl/rv32im_sc_control.sv
vlog -sv rtl/rv32im_sc_core.sv
vlog -sv sim/imem_model.sv sim/dmem_model.sv
vlog -sv tb/tb_core_53.sv
vsim -voptargs=+acc work.tb_core_53
add wave -r sim:/tb_core_53/*
run -all
```

هذه template وليست command set validated against files that do not yet exist. بعد إنشاء RTL يجب اختبار ترتيب compilation، packages/interfaces، top module، ثم حفظ `transcript`.

لكل testbench:
- self-checking `if (...) $fatal(1,...)` أو assertions.
- reproducible random seed.
- watchdog/timeouts لمنع hang.
- PASS message فقط عند اكتمال جميع checks.
- لا تستخدم `$stop` كبديل لتقرير PASS آلي.
- احفظ waveforms للحالات الصعبة: branch, load/store lanes, M divide edge cases, CSR/trap/IRQ.

## 13. Quartus flow

1. Create project and set SystemVerilog sources.
2. Analysis & Elaboration / Analysis & Synthesis حسب نسخة Quartus.
3. Inspect warnings: latch, undriven signals, width truncation, signedness, inferred memory, combinational loops, unused signals.
4. Keep no board assignments now. Do not invent a part number simply to claim a final fitted result.
5. Once device selected, add QSF assignments, SDC clocks/uncertainty/I/O delays and run Fitter/TimeQuest.

A no-error compile only states the HDL passed a specific stage. It does not prove instruction semantics, testbench completeness, or hardware timing closure.

## 14. نظام الاختبارات

لكل واحدة من تعليمات المصفوفة الحالية (54 مدخلاً) unit/instruction coverage ضمن حدود الاختبارات الموثقة. بعد ذلك edge tests, integration, random differential and coverage.

Mandatory edge cases:
- x0 never changes.
- signed/unsigned comparisons at 0x7fffffff vs 0x80000000.
- shift amounts 0 and 31.
- immediate sign boundaries.
- JAL/JALR target and alignment.
- load/store lane offsets; signed/unsigned extension.
- div0 and INT_MIN/-1.
- CSR set/clear source-zero suppression.
- unsupported instruction/CSR causes trap and has no unwanted side effect.
- IRQ disabled vs enabled, pending, MIE, MPIE and MRET return.
- all instructions commit exactly one cycle from accepted instruction input in simulation contract.

### Retire trace interface

Expose verification-only commit signals:
- `retire_valid`, `retire_pc`, `retire_instr`.
- `rd_we`, `rd_addr`, `rd_data`.
- `mem_we`, `mem_addr`, `mem_wmask`, `mem_wdata`.
- `csr_we`, `csr_addr`, `csr_wdata`.
- `trap_valid`, `trap_cause`, `trap_epc`.

Use them to compare every retired instruction to a golden reference. They may be removed or wrapped for final hardware but are essential to robust validation.

## 15. مراحل التنفيذ وبوابات القبول

1. Freeze 54-entry instruction matrix and trap/CSR contract.
2. Architecture diagrams, datapath and control/next-PC truth tables.
3. Golden model and instruction encoders.
4. Build RF/ALU/ImmGen/decoder and small core skeleton.
5. Add RV32I loads/stores/branches/jumps/U/system.
6. Add combinational M extension; timing estimate after synthesis.
7. Add CSR/traps/MRET/external IRQ.
8. Full 54-entry test suite and randomized differential simulation.
9. Quartus generic analysis/synthesis, warnings disposition.
10. Freeze Single-Cycle v1 with logs, source hashes, test evidence.
11. Board evaluation and technology mapping.
12. Optional pipeline fork only if time remains.

### Gate criteria before saying complete
- كل مدخل من الـ54 في مصفوفة ISA له encoding/behavior موثق وتغطية اختبار مناسبة، دون ادعاء exhaustive formal proof.
- all tests pass on RTL simulator and logs are stored.
- no unintended latch/X/control uncertainty.
- no unknown/unresolved warnings that could affect behavior.
- retire trace matches golden model.
- each instruction has one architectural commit edge; no multicycle wait.
- exceptions/interrupts and MRET pass dedicated tests.
- Quartus source compile and synthesis results archived.
- platform-specific timing and hardware validation are explicitly pending until board selected.

## 16. Pipeline optional enhancement

After Single-Cycle v1 accepted:
- fork baseline into a separately versioned pipeline project.
- split IF/ID/EX/MEM/WB.
- add pipeline registers and control propagation.
- add forwarding paths and hazard detection.
- implement load-use stall and branch flush.
- define M-unit latency: to keep pipeline simple, first keep M combinational or add a separately documented multi-cycle functional unit only if the optional design permits it.
- implement precise exceptions/interrupts and retirement ordering.
- compare CPI/IPC, cycle time, Fmax, area and verification complexity versus baseline.

Pipeline is optional; no work on it should jeopardize the accepted 54-entry Single-Cycle core.

## 17. دليل استخدام ملفات المكتبة

- `SOURCE_REGISTER_192_FILES.csv`: لكل عنصر في archive، ما هو، وعلاقته بالمشروع، وما الذي لا يجوز نسخه.
- `PROJECT_DEEP_AUDIT_AR.md`: نتائج فحص المكتبة والكود والمراجع.
- `docs/INSTRUCTION_MATRIX_54.csv`: authoritative instruction list for the current project.
- `VALIDATION_TEST_MATRIX.csv`: verification and coverage matrix.
- `ADR-001`: architecture decision.
- old `RV32IM_Student_Integrated_Core_v1` archive: multi-cycle study/reference only.
- Harris `riscvsingle.sv`: teaching example only.

## 18. مراجع الدراسة مرتبة

**الأولوية 1:** RISC-V Unprivileged Spec (RV32I/M/Zicsr) and Privileged Spec (M traps/CSR/MRET).  
**الأولوية 2:** Harris & Harris Ch.7 Microarchitecture + Lec08 Single-Cycle.  
**الأولوية 3:** Harris Lab13 Single-Cycle and companion `riscvsingle.sv` for guided implementation study.  
**الأولوية 4:** Arabic CPU/Control/Branch/RAM lectures for foundational understanding.  
**الأولوية 5:** Harris Ch.9/MMIO and NXP I2C spec after the core is stable.  
**Optional:** Pipeline lectures Lec12/Lec13 and Ch.7 pipeline segment after base acceptance.  
**Study only:** Multi-Cycle Labs 14/15, cache/VM/TLB and peripheral labs.

## 19. References

- RISC-V ISA official docs: https://docs.riscv.org/reference/isa/
- RISC-V ISA manual snapshot (draft; not normative for release): https://riscv.github.io/riscv-isa-manual/snapshot/spec/
- RISC-V Unprivileged PDF contained in user archive: `مراجع مهمة/مراجع مهمة/riscv-unprivileged.pdf`.
- RISC-V Privileged PDF contained in user archive: `مراجع مهمة/مراجع مهمة/riscv-privileged.pdf`.
- Harris & Harris textbook companion sources contained in `hiiirs.zip`.
- Vassar Single-Cycle lecture and UW/NJU materials retained in prior reference pack; treat academic examples as subsets, not specifications.

**Final policy:** the core comes first. Platform, board, pinout and peripheral choices come later, based on measured behavior and actual requirements—not assumptions from an unrelated lab kit.