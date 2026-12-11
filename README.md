# مشروع التخرج — RISC-V RV32IM (32-bit)

## أحدث حالة موثقة — 11 ديسمبر 2026
- الفرع: `hardening/trap-illegal-mei-priority-20261211`
- آخر رأس اجتاز CI: `405010fccf5522f633a76e197905fb055bf1fbc5`
- [CI #880 — 9/9 وظائف ناجحة](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48746732376).
- حزمة CI #880 الوسيطة: Artifact `16501153210`، 224 ملفاً، SHA-256 داخلي `0c8151f37eb3d3c3665656e31cd8291fdd50f0c06968ed304e7a5fe5bc2a2bd1`. يجري توسيع آلية الإصدار لتضمين كل ملفات Git المتتبعة وكل أدلة الوظائف في ZIP واحد.
- ISA: 54 مدخلاً = 40 RV32I بما فيها FENCE + 8 RV32M + 6 Zicsr؛ MRET خارج العد وFENCE.I خارج النطاق.
- Host/Protocol: 17/17 PASS؛ PC-control end-to-end اجتاز Icarus مع Sensor BFM.
- حارس المكتبة: 13 ملفاً مطلوباً، 54 تعليمة، 123 صف تحقق، وخمس نسخ RTL/testbench متطابقة بايتاً ببايت.

## ما أثبته CI #880
Icarus وVerilator وYosys وFormal Booth CSA invariant وDII/Sail وFPGA demo وDE10-Lite wrapper وpackage-release اجتازت جميعها. شملت اختبارات Icarus النواة وRV32I/RV32M/FENCE وCSR/traps وأولوية fetch fault على MEI وUART/I²C وGCC C bare-metal وMachine ISR وتزامن IRQ ومسار PC-to-CPU-to-I²C. [تفاصيل CI #880](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48746732376).

## خريطة حزمة التسليم الشاملة
آلية البناء الجديدة تجمع كل الملفات المتتبعة في Git: RTL، جميع testbenches، firmware C/Assembly وlinker/startup، formal وDII، مشاريع Quartus وقيود SDC، ملفات Questa DO، scripts وtests وhost client، جميع docs ومصفوفات CSV والمكتبة العربية وملفات الجذر. وتجمع أدلة الوظائف من التشغيل نفسه تحت `CI_EVIDENCE/<artifact-name>/`، مع SHA-256 وحجم لكل ملف في `PACKAGE_MANIFEST.json`.

تُستبعد فقط بيانات Git الداخلية والـcache ومخرجات البناء المؤقتة غير المتتبعة. لا تُستبعد ملفات RTL أو الاختبارات أو firmware أو وثائق المشروع المتتبعة.

## حدود الإثبات
- وجود Questa DO scripts وفحصها ساكناً لا يثبت تشغيل `vlog/vsim`.
- وجود Quartus QPF/QSF/SDC وفحصها ساكناً لا يثبت Analysis & Synthesis/Fitter/TimeQuest.
- لا يوجد إثبات برمجة DE10-Lite فعلية أو اختبار حساس أو USB-UART حقيقي.
- توافق الذاكرة غير المتزامنة مع Block RAM وزمن الوصول ما زال OPEN BLOCKER.
- `misa=0` واكتشاف قدرات المنصة، والتقاط النبضات القصيرة للمقاطعة الخارجية، واختبار single-cycle شامل، وRISC-V ACT/formal proof الكامل نقاط مفتوحة.
- اللوحة والحساس الفيزيائي اختياريان/مشروطان بتوفر العتاد.

## حماية المستودع
PR #17 ما زال Draft/Open/Not merged وقاعدته `feature/mmio-i2c-controller`. لا يتم تعديل `main` أو دمج PR تلقائياً. هذا مشروع RV32IM 32-bit مستقل عن CPU16 ذي 14 تعليمة.

## مراجع
- [التدقيق الهندسي](docs/DEEP_AUDIT_2026-12-11.md)
- [حالة التنفيذ](docs/IMPLEMENTATION_STATUS.md)
- [خطة التحقق](docs/VERIFICATION_PLAN.md) · [النتائج](docs/VERIFICATION_RESULTS.md)
- [المتطلبات المعتمدة](docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md)
- [المعمارية والواجهات](docs/ARCHITECTURE_AND_INTERFACE.md)
- [مصفوفة ISA 54](docs/INSTRUCTION_MATRIX_54.csv) · [مصفوفة التحقق](docs/VALIDATION_TEST_MATRIX.csv)
- [دليل Quartus/Questa](quartus_simulation/README_AR.md) · [مكتبة RISC العربية](مشروع%20RISC/README.md)
