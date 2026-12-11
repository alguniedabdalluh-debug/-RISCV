# مواصفة حزمة التسليم الشاملة — RV32IM Quartus/Questa + CI Evidence

## الهدف
حزمة مرتبطة برأس Git مختبَر تضم جميع الملفات المتتبعة في مستودع RV32IM وكل أدلة CI المنشورة من التشغيل نفسه، مع الحفاظ على أسماء UTF-8 العربية.

## المصدر
استخدم `git ls-files` لجمع كل الملفات المتتبعة، لا قائمة يدوية. يشمل ذلك RTL وtestbenches وGTKWave، firmware C/Assembly وlinker/startup/trap، formal وDII، كل scripts وtests وhost client/protocol، جميع docs ومصفوفات CSV والمكتبة العربية، Quartus QPF/QSF وSDC، وQuesta DO scripts وworkflows وملفات الجذر. استبعد فقط Git internals وcache وbuild/dist المؤقتة غير المتتبعة.

## أدلة CI
نزّل كل artifacts من workflow run واحد يطابق source_head إلى `CI_EVIDENCE/<artifact-name>/`: Icarus، Verilator، Yosys، Formal CSA، Direct DII، Sail، FPGA demo، DE10-Lite wrapper، GCC baseline، GCC I²C ISR، GCC UART ISR، PC-control، ولقطة مكتبة RISC، إضافة إلى package preflight log. أي artifact مطلوب غير موجود يجب أن يفشل الإصدار.

## Manifest والتحقق
SHA كامل 40 خانة للرأس؛ أعداد ملفات المصدر والأدلة؛ لكل ملف archive path وrole والحجم وSHA-256؛ file_count يساوي عناصر ZIP بما فيها manifest؛ رفض duplicate/absolute/traversal/symlink paths؛ ZIP metadata ثابتة؛ sidecar SHA-256؛ واختبارات UTF-8 والشمول وتطابق manifest وثبات الناتج.

## حدود Questa وQuartus
وجود QPF/QSF/SDC وDO scripts لا يثبت تشغيل الأدوات. لا تدّعِ Questa vlog/vsim أو Quartus Analysis & Synthesis/Fitter/TimeQuest أو SOF أو لوحة فعلية إلا مع logs/reports أصلية وفحصها.

## بوابة الإصدار وسلامة الفروع
ابنِ فقط بعد نجاح كل وظائف التحقق، checkout exact tested head، تنزيل artifacts من نفس run، تشغيل preflight والاختبارات، بناء ZIP وchecksum، ثم تنزيله مستقلاً وفحصه. العمل على فرع hardening/trap-illegal-mei-priority-20261211 فقط؛ لا تعدّل main ولا تغير قاعدة PR #17 ولا تدمجه، ولا تغيّر RTL الوظيفي ضمن التغليف.
