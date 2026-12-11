# خطة التنفيذ والتحقق — RV32IM — 11 ديسمبر 2026

## خط الأساس وحماية الفروع
- [x] تثبيت RTL baseline عند f8c6b1117a7f2226f78e0a3d5af4131f2695ad71.
- [x] CI #807 نجح 7/7 وظائف على هذا الرأس.
- [x] إبقاء main منفصلاً وPR #17 مسودة مفتوحة وغير مدمجة.

## تصميم وحزم التسليم
- [x] مراجعة مشروعي QPF/QSF وtop-levels ومصادر RTL/firmware.
- [x] إصلاح UART dependency الناقصة داخل run_integration.do وعزل مكتبات Questa.
- [x] إضافة فاحص Quartus للمشروعين ومسار HEX_FILE/IMEM_INIT_FILE.
- [x] بناء أدوات أرشفة ZIP UTF-8 وتضمين manifest وSHA-256.
- [x] اختبار حفظ الأسماء العربية وثبات byte output عند تكرار البناء.
- [ ] إنشاء artifact نهائي من CI الجديد بعد اكتمال جميع الوظائف.
- [ ] رفع ZIP النهائي إلى مكتبة المشروع بعد فحص محتواه وSHA.

## الاختبارات والأدلة
- [x] مراجعة CI #807: Icarus + Verilator + Yosys + CSA + DII/Sail + FPGA demo؛ 7/7 وظائف ناجحة.
- [x] مراجعة سجلات RV32I/RV32M/Booth/CSR/traps/FENCE/UART/I2C/GCC/PC-control والموجات VCD/FST.
- [x] إعادة تشغيل 14 اختبار Python لـPC-control محلياً.
- [x] تشغيل ISA/library/Questa/Quartus static checks محلياً.
- [x] اختبار archive/package builders: 2/2.
- [ ] تشغيل Questa الفعلي على أربعة smoke/integration tests ومراجعة WLF.
- [ ] تشغيل Quartus Analysis & Synthesis وحفظ التقرير.
- [ ] لا يبدأ Fitter/TimeQuest قبل تحديد target FPGA والقيود الفيزيائية.

## نسبة الإنجاز
- [x] حساب تقدير موزون 92.29% ≈ 92.3% مع rubric معلن وحدود واضحة.
- [ ] إعادة تقييم الوزن فقط عند ظهور أدلة جديدة على exact head؛ لا ترفع النسبة لمجرد إنشاء وثائق/ZIP.

## القبول والإغلاق
- [ ] تطابق source، المكتبة، artifact، manifest وSHA.
- [ ] مراجعة المشرف لقرارات misa=0/IRQ pulse/memory inference.
- [ ] الحفاظ على main دون تعديل وعدم دمج PR #17 دون قرار منفصل.
