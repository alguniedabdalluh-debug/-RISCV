# أحدث لقطة حالة — مشروع التخرج RISC-V RV32IM (11 ديسمبر 2026)

- الفرع: `hardening/trap-illegal-mei-priority-20261211`
- آخر رأس اجتاز CI: `405010fccf5522f633a76e197905fb055bf1fbc5`
- [CI #880 — 9/9 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48746732376).
- PR #17: [Draft / Open / Not merged](https://github.com/alguniedabdalluh-debug/-RISCV/pull/17)، وقاعدته `feature/mmio-i2c-controller`.
- ISA: 54 مدخلاً = 40 RV32I بما فيها FENCE + 8 RV32M + 6 Zicsr؛ MRET خارج العد وFENCE.I خارج النطاق.
- حارس المكتبة: 13 ملفاً مطلوباً، 54 تعليمة، 123 صف تحقق، وخمس نسخ RTL/testbench متطابقة بايتاً ببايت.
- Host/Protocol: 17/17 PASS؛ PC-control end-to-end اجتاز Icarus مع Sensor BFM.

## ما أثبته CI #880
Icarus وVerilator وYosys وFormal CSA invariant وDII/Sail وFPGA demo وDE10-Lite wrapper وpackage-release اجتازت جميعها. شملت الاختبارات Trap/CSR وRV32I/RV32M وFENCE وUART/I²C وGCC C bare-metal وMachine ISR وتزامن IRQ ومسار PC-to-CPU-to-I²C.

## حدود الأدلة
- Questa الفعلي `vlog/vsim` لم يثبت تشغيله.
- Quartus Analysis & Synthesis/Fitter/TimeQuest لم يثبت تشغيله.
- لا توجد نتائج لوحة DE10-Lite أو حساس أو USB-UART فيزيائية.
- async memory to Block RAM mapping/latency و`misa=0` capability discovery وexternal short-pulse capture واختبار single-cycle الشامل ما زالت مفتوحة.
- اللوحة والحساس الفيزيائي اختياريان/مشروطان بتوفر العتاد.

[التقرير الهندسي](../docs/DEEP_AUDIT_2026-12-11.md) · [CI #880](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48746732376) · [دليل Quartus/Questa](../quartus_simulation/README_AR.md).

## فهرس المكتبة
1. [تعريف المشروع والنطاق](01_تعريف_المشروع_والنطاق.md)
2. [المعمارية والواجهات](02_المعمارية_والواجهات.md)
3. [التحقق والمحاكاة والنتائج](03_التحقق_والمحاكاة_والنتائج.md)
4. [مرجع ISA وسياسات CSR](04_مرجع_ISA_وسياسات_CSR.md)
5. [مخاطر FPGA وخطة الإكمال](05_مخاطر_FPGA_وخطة_الإكمال.md)
6. [سجل التدقيق والقرارات](06_سجل_التدقيق_والقرارات.md)
7. [المراجع الرسمية والمصادر](07_المراجع_الرسمية_والمصادر.md)
8. [قرار الذاكرة المنطقية المضغوطة](08_قرار_الذاكرة_المنطقية_المضغوطة.md)
9. [I²C MMIO والتكامل والحدود](09_I2C_MMIO_والتكامل_والحدود.md)
10. [UART MMIO والتحقق](10_UART_MMIO_والتحقق.md)
11. [مصفوفة التعليمات 54](مصفوفة_التعليمات_54.csv)
12. [مصفوفة التحقق](مصفوفة_التحقق.csv)

يجب إبقاء نسختَي CSV متطابقتين بايتاً ببايت، ونسخ RTL/testbench داخل المكتبة مطابقة لمصادر الجذر؛ يفحص `scripts/check_risc_library.py` هذه القيود.
