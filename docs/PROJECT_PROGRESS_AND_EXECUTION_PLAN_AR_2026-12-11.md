# تقرير الحالة الهندسية ونسبة الإنجاز وخطة الإكمال — RV32IM

**التاريخ:** 11 ديسمبر 2026  
**مرجع أدلة RTL/CI:** \`7096755fcf20a8c6c6ba3ae8d95d46f3d2b1c910\` — CI #853، ثماني وظائف تحقق ناجحة ووظيفة package-release ناجحة.  
**فرع العمل:** \`hardening/hdl-cross-simulator-20261211\`  
**PR #17:** Draft / Open / Not merged، وهو PR مستقل على فرع audit/engineering-audit-2026-12-08 وقاعدته \`feature/mmio-i2c-controller\` وليست \`main\`.

> هذه نسبة هندسية موزونة للتصميم الرقمي، وليست شهادة اعتماد أو قياساً آلياً للتغطية. نتيجة CI #853 تخص رأس المصدر المذكور، وأعادت تشغيل اختبارات Icarus وVerilator وYosys والتكامل ومرجعيات DII/Sail. فحوص Quartus وQuesta ما زالت ساكنة؛ لم يثبت تشغيل vlog/vsim أو Quartus Analysis & Synthesis/Fitter/TimeQuest فعلياً.

## 1. الملخص التنفيذي

وصل التصميم الرقمي إلى مرحلة متقدمة: نواة RV32IM/Zicsr، Machine-mode traps/interrupts/MRET، I²C وUART عبر MMIO، تكامل النظام، firmware C مبني فعلياً بـGNU RISC-V GCC، وبروتوكول PC-control خضعت لاختبارات رقمية. اجتازت وظائف التحقق الثماني في CI #853: Icarus، Verilator، Yosys، إثبات Booth CSA المحدود، محاكاة FPGA demo وغلاف DE10-Lite، ومرجعيات DII وSail. وظيفة package-release نجحت بعد تفعيلها على فروع hardening/*.

تمت مراجعة نتائج CI #853. أضيف فاحص ساكن للمشروعين العامّين ولمشروع DE10-Lite، مع فحص الجهاز و17 تعييناً للأرجل ومعايير I/O وSDC ومصادر RTL وصورة firmware. أضيف اختبار مرشح I2C لرفض نبضات 20ns و40ns واختبار غلاف DE10-Lite، وأعيد تشغيلهما في CI. لا يُدّعى تشغيل \`vsim/vlog\` أو Quartus Analysis & Synthesis/Fitter/TimeQuest؛ لا توجد WLF أو تقارير Quartus جديدة من تشغيل فعلي.

## 2. النطاق المعتمد

التصميم هو معالج/متحكم RISC-V بعرض 32 بت، وفق استمارة التسجيل:
- 40 مدخلاً من RV32I، متضمنة FENCE.
- 8 عمليات RV32M: MUL/MULH/MULHSU/MULHU/DIV/DIVU/REM/REMU.
- 6 عمليات Zicsr. المجموع 54 مدخلاً فريداً.
- MRET مسار privileged إضافي وخارج عدّ الـ54؛ FENCE.I خارج النطاق لأنه يتبع Zifencei.
- Machine-mode CSRs/traps/interrupts، I²C للمستشعرات وUART للتصحيح ونقل البيانات.
- برنامج bare-metal C وواجهة تحكم PC فوق UART.
- النموذج الفيزيائي FPGA والحساس الفعلي مشروطان بتوفر العتاد؛ نجاح BFM ليس اختباراً مادياً.

## 3. ما تم تصميمه

### 3.1 النواة ومسار البيانات
\`rtl/rv32im_zicsr_singlecycle_core.sv\` ينفذ datapath 32-bit، وPC، وملف سجلات x0–x31، وفك التعليمات والتحكم وALU والفروع والقفز وload/store lanes، وواجهات ذاكرة بقراءة combinational وكتابة متزامنة عند الحافة. هذه الذاكرة ملائمة لنموذج single-cycle الحالي، لكنها قد تحد من استنتاج block RAM متزامنة دون تغيير الكمون/البنية.

### 3.2 RV32M وBooth
\`rtl/rv32m_booth_radix4.sv\` يطبق modified radix-4 Booth وpartial products وcarry-save reduction وجامعاً نهائياً. القسمة والباقي جزء من datapath النواة. الاختبار الشكلي المتوفر يثبت invariant جمع محدداً لمرحلة CSA فقط، ولا يثبت كامل المضاعف أو المعالج.

### 3.3 CSR وMachine mode
توجد مسارات mstatus/mie/mtvec/mscratch/mepc/mcause/mtval وmip، وعدّادات mcycle/minstret، وصلاحيات CSR، والاستثناءات المتزامنة والمقاطعة الخارجية ومخرج MRET. سياسة \`misa=0\` قرار تنفيذ غير مكتمل من ناحية اكتشاف الخصائص البرمجية؛ يلزم توثيق mechanism المنصة. المقاطعة الخارجية متزامنة وlevel-sensitive، ولا يوجد إثبات لالتقاط نبضات قصيرة جداً أو event FIFO.

### 3.4 I²C MMIO
\`rtl/i2c_master_mmio.sv\` ينفذ master بعناوين 7-bit، وopen-drain (يسحب LOW أو يحرر الخط)، START وRepeated START وSTOP وWRITE/READ وACK/NACK وclock stretching وtimeouts وIRQ/W1C. قاعدة MMIO هي \`0x40000000\` ونطاق السجلات حتى \`0x40000020\`.

### 3.5 UART MMIO
\`rtl/uart_mmio.sv\` ينفذ 8N1 وTX/RX LSB-first وbaud divider وstatus/error flags وRX read-to-clear ومصادر interrupt sticky/W1C. قاعدة MMIO هي \`0x40000100\` ونطاق السجلات حتى \`0x40000114\`.

### 3.6 تكامل النظام
\`rtl/rv32_mmio_i2c_demo_top.sv\` يربط CPU وIMEM/DMEM وI²C وUART، ويجمع مصادر IRQ الخارجية وI²C وUART. \`rtl/rv32_fpga_demo_top.sv\` top تجريبي صغير للـFPGA؛ \`rtl/rv32_dii_endpoint_top.sv\` endpoint للتحقق المرجعي وليس top للوحة.

### 3.8 أولوية الاستثناءات المتزامنة على المقاطعات
أظهرت مراجعة RTL أن فحص MEI كان يسبق فك تعليمة load/store، ما قد يحجب استثناءً متزامناً مثل misaligned load/store أو load/store access fault. عُدّل ترتيب القرار بحيث تُفك التعليمة أولاً وتُحسم أخطاؤها المتزامنة، ثم تُقبل MEI فقط إذا لم ينتج استثناء متزامن. عند أخذ المقاطعة تُلغى كتابة السجل وكتابة الذاكرة في التعليمة الحالية.
اختبار `tb_trap_csr.sv` يغطي أربع حالات متزامنة مع MEI: load misalignment (cause 4)، load access fault (cause 5)، store misalignment (cause 6)، وstore access fault (cause 7)، ويتحقق من MEPC/MTVAL ومن عدم حدوث أثر كتابة للذاكرة. نجح الاختبار في Icarus، كما اجتازت اختبارات تكامل IRQ في Icarus وVerilator.

### 3.7 التحكم من PC وبرمجيات C
\`host/rv32pc/\` يحتوي client/protocol. Firmware على المعالج يقبل أوامر محددة ضمن whitelist ويتعامل مع المستشعر عبر I²C MMIO. بروتوكول v1 يستخدم framing وCRC16 CCITT-FALSE؛ CRC لا يوفر مصادقة تشفيرية، ولا يتيح البروتوكول الوصول العشوائي إلى MMIO أو التحكم المباشر في SCL/SDA.

## 4. ما تم اختباره — CI #853

| المجال | نتيجة الاختبار الموثقة |
|---|---|
| ISA/library integrity | 54 تعليمة فريدة؛ 13 ملف مكتبة مطلوب؛ 121 صف تحقق؛ ملفات CSV متزامنة وروابط README داخلية سليمة |
| RV32I ALU full-core | 190,000 تحقق، بالإضافة إلى 800 مقارنة differential |
| RV32M full-core | 100,000 تحقق عبر 12,500 زوج معاملات × 8 عمليات |
| Booth arithmetic | 401,024 تحقق signedness عبر 100,256 زوج معاملات |
| Decoder safety | 10,000 تعليمة عشوائية دون X/Z على إشارات التحكم المفحوصة |
| Traps/CSR | 320 حدث مراقبة: 291 retirement و29 trap؛ مع أولوية أخطاء fetch/load/store والمحاذاة على MEI وMRET |
| FENCE | ترتيب محافظ وFENCE.TSO والـreserved encodings؛ FENCE.I تبقى غير مدعومة |
| UART unit | 8N1 TX/RX، LSB-first، glitch rejection، framing/overrun، busy TX، baud validation وIRQ/W1C |
| CPU-UART polling | TX=\`0xA5\` وRX=\`0x3C\`، read-to-clear وRAM pass markers |
| UART Machine ISR | برنامج GCC C، 7 traps، RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN و17 بايت TX |
| I²C protocol | START/Repeated START/STOP، 7-bit R/W، ACK/NACK، 16 seeded writes، stretching، timeout/recovery، W1C وreset mid-byte |
| I²C divider | 50MHz/400kHz=62، 50MHz/100kHz=249، 1MHz/100kHz=4 |
| I²C input filter | SDA/SCL reject 20ns and 40ns spikes at 50MHz; stable LOW/HIGH accepted; Icarus + Verilator |
| DE10-Lite wrapper | board top compiled and end-to-end sensor BFM regression passed; separate Quartus static target preflight passed |
| CPU-I²C integration | Sensor BFM يعيد \`0x5A\` مع DONE IRQ/W1C/MRET |
| GCC G1 | 2,334 retired، 13 UART bytes، DMEM load/store وMUL/DIVU/REMU |
| GCC G2 | 24,562 retired، I²C sensor BFM=\`0x5A\`، ISR/W1C/MRET و15 UART bytes |
| GCC G3 | 4,340 retired، 7 traps، UART RX/TX/error ISR و17 TX bytes |
| PC-control | 14/14 Python FakeSerial/protocol unit tests |
| PC→CPU→I²C | READ_REG=\`0x5A\`، WRITE_REG=\`0xC3\`، ACK/STOP، CRC response وإعادة مزامنة بعد frame مبتور |
| Waveforms | VCD/FST من CI، وفحص تحويل Booth VCD→FST→VCD؛ هذه ليست Questa WLF |
| independent jobs | Verilator lint، Yosys structural، CSA invariant، FPGA demo، DII وSail reference: نجحت وظائف التحقق الثماني |

**روابط الأدلة:** [CI #853](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749)، [حزمة Quartus/Questa (222 ملفاً)](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749/artifacts/16490122875)، [Icarus simulation log](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749/artifacts/16490067404)، [Verilator evidence](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749/artifacts/16489577819)، [DE10-Lite wrapper evidence](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749/artifacts/16489947098)، [Sail reference log](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749/artifacts/16490840206)، و[project library snapshot](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48720524749/artifacts/16490057527).

**حزمة الإصدار:** `RV32IM_QUARTUS_QUESTA_CI_7096755fcf20a8c6c6ba3ae8d95d46f3d2b1c910.zip`، 222 ملفاً، SHA-256: `d7520d1863a84804b60e8dcb01cf96ed3d3b2a563f19424e93dc37d73feef3bb`. ملف SHA-256 مرفق داخل Artifact نفسه. الحزمة تضم ملفات RTL وtestbench وfirmware وملفات Questa وQuartus وقيود DE10-Lite وأدلة Icarus والمكتبة. لا تعني الحزمة أن Questa أو Quartus شُغّلا فعلياً.

## 5. حالة Questa وQuartus

### Questa
أصلح اعتماد UART المفقود في \`run_integration.do\`، وعُزلت مكتبات اختبارات Questa الخمسة وأضيفت فحوص PASS/transcript/WLF. static checker اجتاز CI #853 (6 ملفات DO، مع إغلاق اعتماديات RTL وtestbench والـfirmware). المشغل التجميعي يتضمن خمسة اختبارات smoke/integration مستقلة: I²C unit، I²C input filter، CPU/I²C integration، core smoke وFPGA demo. وهذا لا يعني تشغيل جميع testbenches في Questa؛ التغطية الرقمية الأوسع موجودة في Icarus/CI.

المتبقي إثباتياً: تشغيل \`vlog\` ثم \`vsim\` و\`run -all\` على بيئة Questa حقيقية، حفظ transcripts، فتح WLF وفحص clock/reset وواجهات I/O والإشارات الداخلية.

### Quartus
يوجد مشروعان board-neutral:
1. \`RISCV_FPGA_Demo.qpf/.qsf\` مع top \`rv32_fpga_demo_top\` و\`firmware/demo.hex\`.
2. \`quartus_simulation/quartus/RISCV_I2C_Demo.qpf/.qsf\` مع top \`rv32_mmio_i2c_demo_top\` وخمس وحدات RTL بينها UART وصورة \`i2c_mmio_demo.hex\`.

تم إضافة top-level \`IMEM_INIT_FILE\` override لمسار صورة ROM في QSF المتداخل، وأداة \`scripts/check_quartus_project.py\` تفحص QPF/QSF/top ومصادر RTL وHEX ومسار parameter في المشروعين. هذا preflight ساكن فقط، وليس دليلاً على أن Quartus قبل الإعداد أو نفذ synthesis.

تمت إضافة هدف DE10-Lite مستقل يحدد الجهاز 10M50DAF484C7G و17 pin assignments ومعايير I/O وملف SDC. فاحص Quartus الساكن يتحقق من ذلك ومن ستة مصادر RTL وصورة firmware. هذا لا يثبت تشغيل Quartus أو نجاح Analysis & Synthesis/Fitter/TimeQuest؛ يجب مراجعة تقارير TimeQuest للمسارات غير المقيدة وإضافة قيود I/O الخارجية وفق مواصفات المستشعر وUSB-UART. لا تعتبر إعدادات QSF/SDC إثباتاً لنجاح Fitter أو TimeQuest أو SOF؛ شغّلها محلياً وراجع unconstrained I/O paths. تقارير Quartus التاريخية التي تستهدف Cyclone V لا تُنسب إلى هذه الحزمة ولا إلى MAX 10.

## 6. نسبة الإنجاز وطريقة حسابها

**التقدير الموزون الحالي للتصميم الرقمي: 92.3%.** حُدد وزن لكل مجال، ثم قيّمنا اكتمال RTL والتكامل واختبارات regression والأدلة. هذه ليست نسبة مستخرجة من عدد الأسطر أو code coverage، ولا تعتبر يقيناً رياضياً.

| المجال | الوزن | إكمال المجال | المساهمة |
|---|---:|---:|---:|
| RV32I core/datapath/control | 23% | 94% | 21.62% |
| RV32M multiplier/divider | 10% | 98% | 9.80% |
| Machine CSR/traps/interrupt/MRET | 14% | 90% | 12.60% |
| I²C MMIO | 10% | 94% | 9.40% |
| UART MMIO | 10% | 94% | 9.40% |
| PC-control protocol/client/firmware | 8% | 90% | 7.20% |
| GCC bare-metal integrations | 10% | 95% | 9.50% |
| Digital verification/CI | 8% | 94% | 7.52% |
| Quartus/Questa configuration and actual runs | 4% | 60% | 2.40% |
| Documentation/library/reproducibility | 3% | 95% | 2.85% |
| **الإجمالي** | **100%** | — | **92.29% ≈ 92.3%** |

الكسور العشرية دقيقة حسابياً للأوزان المعلنة، لكن تقييم درجات المجالات يبقى حكماً هندسياً. نسبة الإكمال تخص التصميم والتحقق الرقمي؛ لا تشمل النموذج المادي الاختياري. تبقى 7.7 نقاط تقريباً في أدلة Questa/Quartus الفعلية، وإغلاق قرارات معمارية وتوثيقها، وإكمال مراجعة موجات الأدوات المستهدفة.

## 7. ما تبقى وخطة التنفيذ

### P0 — تشغيل الأدوات المستهدفة
1. على محطة Questa: تحقق من \`vsim -version\`، ثم \`python3 scripts/check_questa_scripts.py\` ثم \`vsim -c -do quartus_simulation/sim/questa/run_all.do\`.
2. احتفظ بـ\`build/questa_run_all.log\` وملفات logs الأربعة وdriver logs وWLF.
3. معيار القبول: خروج كل عملية برمز صفر، PASS marker لكل testbench، لا Fatal/Error/assertion failures، وفتح WLF وفحص إشارات الساعة والreset والواجهات.
4. افتح مشروع Quartus المتداخل ثم المشروع compact في إصدار Quartus المحدد؛ نفذ Analysis & Synthesis واحتفظ بالـreport ونسخة QSF وإصدار الأداة. شغّل Fitter وTimeQuest للهدف DE10-Lite المحدد، واحتفظ بالتقارير وإصدار الأداة، وافحص كل التحذيرات وunconstrained I/O paths وclock slack.

### P1 — تقوية وقرارات التصميم
1. توثيق capability discovery مع سياسة \`misa=0\` واعتمادها من المشرف.
2. تقرير الحاجة إلى event latch لنبضات external IRQ القصيرة واختبارها إن دخلت النطاق.
3. مراجعة memory inference لأن القراءة asynchronous؛ اتخاذ قرار موثق بين logic memory وتغيير latency لاستنتاج BRAM.
4. توسيع التحقق المرجعي/formal عند الحاجة وعدم تسمية CSA invariant أو DII/Sail المحدود إثباتاً كاملاً أو RISC-V ACT.
5. مراجعة timeout/recovery وwaveforms للـI²C/UART بعد تشغيل Questa.

### P2 — التحقق الفعلي من DE10-Lite
تم إعداد board target والـpinout وSDC والغلاف الرقمي. المتبقي تشغيل Quartus الفعلي ومراجعة Fitter/TimeQuest، ثم بعد نجاح التقارير والتأكد من pull-ups و3.3V levels وUSB-UART المتوافق: برمجة DE10-Lite واختبار I²C/UART مع حساس فعلي. لا توجد حالياً نتائج bring-up مادي.

| البوابة | معيار القبول | المخرج |
|---|---|---|
| Baseline | SHA وCI 8/8 | manifest + artifacts |
| Static/package | checker للـISA/library/Questa/Quartus وUTF-8 package tests | ZIP + SHA256 |
| Questa | 5 process exits=0 وPASS وWLF قابلة للفحص | transcripts + WLF report |
| Quartus | سجل إصدار/Analysis & Synthesis وwarnings مصنفة | reports + QSF مجرّب |
| Hardening | ADR واختبار لكل قرار | commits + regressions |
| Delivery | تطابق source/library/evidence | حزمة تسليم نهائية |
| FPGA optional | part/pins/SDC + قياسات فعلية | تقرير bring-up منفصل |

## 8. الحدود المعروفة

- Sensor BFM ليس حساساً فعلياً، وFakeSerial/UART BFM ليس كابل USB-UART مادياً.
- Icarus/Verilator/Yosys/DII/Sail هي أدلة على الاختبارات المحددة فقط، وليست RISC-V ACT.
- CSA formal يثبت invariant جمع مرحلة compressor لا صحة النواة كلها.
- لا يوجد توقيت FPGA أو formal proof كامل للنواة.
- CI #853 شغّل Icarus/Verilator/Yosys والاختبارات المرجعية ومحاكاة غلاف اللوحة؛ لم يشغّل Questa ولا Quartus.
- لم يُعدل \`main\` ولم يدمج PR #17.
