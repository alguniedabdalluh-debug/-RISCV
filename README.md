# مشروع التخرج — RISC-V RV32IM (32-bit)

## أحدث حالة تحقق مؤكدة — 11 ديسمبر 2026

- الفرع: `hardening/trap-illegal-mei-priority-20261211`
- **آخر رأس اجتاز CI قبل تحديث هذا التوثيق:** `2d0bef595d5e0b200012813f7244debf3e587240`
- **CI #884 — 9/9 وظائف ناجحة:** [سجل التشغيل](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48754618901) — Run ID `48754618901`.
- شملت الوظائف التسع Icarus simulation، Verilator lint، Yosys structural check، Formal CSA invariant، Direct DII، Sail RVFI-DII، FPGA demo، DE10-Lite wrapper، وpackage-release.
- **حزمة CI #884:** Artifact `16506621715`، باسم `rv32im-quartus-questa-package-2d0bef595d5e0b200012813f7244debf3e587240`؛ SHA-256 للأرشيف الخارجي وفق GitHub: `64466009ae09fb1ef3fdf3e7bac404a9b73e2cf3d3565af2c64bd4dc5cb673a6`.
- هذا المشروع خاص بنواة RV32IM ذات 32 بت؛ لا تخلطه مع مشروع CPU16 ذي 14 تعليمة.

## نطاق التصميم المعتمد

- RV32IM + Zicsr، نواة Single-Cycle بعرض 32 بت، وMachine-mode traps/interrupts.
- ISA: **54 مدخلاً** = 40 RV32I بما فيها FENCE + 8 RV32M + 6 Zicsr. MRET خارج العد، وFENCE.I خارج النطاق. لا توسع العدد دون مراجعة واعتماد.
- MMIO لـUART وI²C، مع واجهة PC-control فوق UART، وبرامج C bare-metal مبنية باستخدام GNU RISC-V GCC.
- DE10-Lite والحساس الفيزيائي اختياريان/مشروطان بتوفر العتاد وفق الاستمارة؛ لا يمثلان شرط قبول أساسي للتصميم الرقمي.

## ما أثبته CI #884

- اختبارات RV32I/RV32M وTrap/CSR وFENCE وinterrupt masking وmemory access faults وdecoder X-safety.
- UART MMIO وCPU polling TX/RX وبرنامج GCC C لـUART Machine ISR مع RX/TX_DONE/error cases.
- I²C MMIO وinput spike filter وdivider rounding وتكامل CPU مع Sensor BFM وIRQ/W1C/MRET.
- simultaneous external/I²C/UART IRQ regression.
- بناء وتشغيل GNU RISC-V GCC C bare-metal، بما في ذلك برنامج C للتحكم بالحساس عبر I²C وMachine ISR.
- PC-control framing/CRC/stream recovery، firmware، واختبار PC-to-CPU-to-I²C sensor protocol end-to-end.
- Verilator cross-simulator regressions، Yosys structural checks، DII/Sail bounded reference checks، ومحاكاة FPGA demo وDE10-Lite wrapper.
- Host protocol tests موثقة في مراجعة التسليم: 17/17 PASS. لا يعني ذلك اختبار USB-serial أو حساس مادي.

## تحقق Questa المحلي — 11 ديسمبر 2026

شُغّلت فعلياً على جهاز المستخدم Questa Altera Starter FPGA Edition 2025.2، واجتازت الاختبارات الخمسة المحددة: I²C Master MMIO، I²C Input Filter، RV32 MMIO/I²C Integration، RV32IM/Zicsr Core Smoke، وFPGA Compact Demo. كما اكتمل مشغل المجموعة `run_all.do` للعمليات الخمس. السجلات تعرض PASS وErrors=0؛ التحذير الواحد في كل تشغيل مرتبط بخيار `+acc`.

- تقرير الأدلة: [التحقق المحلي باستخدام Questa — RV32IM](docs/LOCAL_QUESTA_VALIDATION_2026-12-11_AR.md).
- سجل `ggg-14.txt` يحسم علامة PASS لاختبار Integration؛ عدم ظهورها في فحص `ggg_13.txt` كان false negative بسبب نمط البحث.
- ملفات WLF الخمسة موجودة وغير فارغة؛ لم يثبت التدقيق فتحها كلها أو مراجعة موجاتها يدوياً.
- تغييرات `onfinish` و`onbreak` وتعديل RAM process موثقة كتعديلات محلية. لا تعتبرها متزامنة مع RTL/DO في GitHub أو ZIP حتى تتم مراجعتها ودمجها عمداً.

## مراجعة ggg-23 — ترجمة RTL دون تشغيل محاكاة وظيفية

- تقرير التدقيق: [Questa ggg-23 RTL Compile Audit](docs/QUESTA_GGG23_RTL_COMPILE_AUDIT_2026-12-11_AR.md).
- نجحت ترجمة مكتبات Questa/Altera ووحدات RTL الست الظاهرة في السجل باستخدام `vlog`، مع 0 errors و0 warnings.
- لم يُحمّل testbench أو تصميم للمحاكاة؛ انتهى السجل بـ`No Design Loaded!` بعد أوامر `run`. لذلك التصنيف الصحيح هو **RTL compilation PASS / RTL functional simulation NOT RUN**، وليس Simulation PASS.
- الخطوة التالية تحميل testbench صحيح صراحةً باستخدام `vsim` ثم تشغيله والتحقق من PASS/FAIL marker وسجل الموجات.

## حدود الإثبات — يجب إبقاؤها صريحة
- فحوص QPF/QSF/SDC الساكنة وYosys generic synthesis لا تثبت Quartus Analysis & Synthesis أو Fitter أو TimeQuest أو Fmax.
- محاكاة DE10-Lite wrapper مع BFM ليست برمجة لوحة فعلية أو اختبار حساس/USB-UART مادي.
- توافق قراءة الذاكرة غير المتزامنة مع Block RAM وزمن الوصول ما زال قراراً مفتوحاً لمسار FPGA.
- `misa=0` واكتشاف قدرات المنصة يحتاجان عقداً برمجياً موثقاً.
- عقد external IRQ الحالي level-sensitive؛ التقاط النبضات القصيرة لم يثبت.
- يلزم checker مستقل أشمل لعقد Single-Cycle، وفهرس نهائي يربط المتطلبات بالموجات والسجلات.
- Formal CSA invariant محدود بحفظ مجموع carry-save reduction في Booth؛ ليس إثباتاً كاملاً للمضاعف أو النواة.
- Sail/DII يغطي traces/subsets محددة، وليس RISC-V ACT أو full-core formal proof.
- لا تعلن اكتمالاً مطلقاً 100% أو خلو التصميم من الأخطاء.

## مراجعة التسليم المستقلة

- [تقرير التحقق المحلي باستخدام Questa](docs/LOCAL_QUESTA_VALIDATION_2026-12-11_AR.md).
- التقرير الأحدث الذي يصنف البنود المغلقة والمفتوحة ومعايير الإغلاق وحكم التسليم:
- [المراجعة الهندسية المستقلة قبل التسليم الجامعي — CI #882 مع ملحق CI #884 وQuesta](docs/INDEPENDENT_ENGINEERING_REVIEW_CI882_AR.md)

وثيقة [التدقيق الهندسي السابقة](docs/DEEP_AUDIT_2026-12-11.md) ولقطات الحالة القديمة في `IMPLEMENTATION_STATUS.md` و`VERIFICATION_PLAN.md` تحفظ كسجل تاريخي؛ لا تستخدم إشاراتها التاريخية إلى CI #880 أو الفجوات القديمة كحالة حية بعد CI #884.

## حماية المستودع

- PR #17 يبقى Draft/Open/Not merged وقاعدته `feature/mmio-i2c-controller`; لا تدمجه أو تغيّر base branch تلقائياً.
- لا تنسب نتائج الفرع الحالي إلى `main`.
- لا تعدّل RTL أو توسع ISA لمجرد تحديث الوثائق.

## ملاحظة تتبع

CI #882 اختبر الرأس `904f630c8fdaa55ebda44f9f7f9b28d1d7b75f19`. أضيفت بعده وثيقة المراجعة المستقلة وتحديث README في commits توثيقية منفصلة؛ يجب انتظار CI على الرأس الوثائقي الجديد قبل وصف ذلك الرأس بأنه اجتاز CI. لا تغيّر هذه الوثائق وحدها نتائج CI #882 التاريخية.
